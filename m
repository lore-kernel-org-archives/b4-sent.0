From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 17:51:37 +0300
Subject: [PATCH 1/2] unwind: Fix negative work->bit handling in deferred
 unwinding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-fix-unwind-deferred-bit-handling-v1-1-5b39ef9cb7c7@gmail.com>
References: <20261227-fix-unwind-deferred-bit-handling-v1-0-5b39ef9cb7c7@gmail.com>
In-Reply-To: <20261227-fix-unwind-deferred-bit-handling-v1-0-5b39ef9cb7c7@gmail.com>
To: Josh Poimboeuf <jpoimboe@kernel.org>, 
 Steven Rostedt <rostedt@goodmis.org>
Cc: linux-kernel@vger.kernel.org, Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383098; l=4157;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=Sq4Oxx+gSR3gK8fZBeV7TJYyj+sytXINZCpAPp4VMFA=;
 b=R12ElCksgmN8jm/jUbfiLChYp/WZmb5GK8P6rEssvyiJKOVZWdlaRZxRAJ0zC0l1H2IRgZPUs
 96sO5xZgA0nCHABZv23s1WFxvhsZv8+j7ddP1GkrL6bpslYWgNOi9oW
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 357eda2d7450 ("unwind deferred: Use SRCU
unwind_deferred_task_work()") introduced setting work->bit = -1 in
unwind_deferred_cancel() to prevent cancelled works from issuing new
requests or running callbacks. However, negative work->bit values are
mishandled in three places in kernel/unwind/deferred.c:

1. In unwind_deferred_request(), `bit` is declared as `unsigned long`,
   so `bit = READ_ONCE(work->bit)` sign-extends -1 to ULONG_MAX and
   `if (WARN_ON_ONCE(bit < 0))` is always false and optimized away by
   the compiler. Execution falls through to `BIT(bit)` (undefined shift
   behavior; on x86_64 this wraps to BIT(63)), silently setting bit 63
   in info->unwind_mask and scheduling spurious deferred unwind work
   instead of warning and returning -EINVAL.

2. In process_unwind_deferred(), work->bit is passed directly to
   test_bit(work->bit, &bits) and reloaded for BIT(work->bit) while
   unwind_deferred_cancel() sets work->bit = -1 before
   synchronize_srcu(&unwind_srcu). A concurrent reader can observe -1,
   causing an out-of-bounds read in test_bit(-1, &bits) (and undefined
   shift behavior in BIT(-1) if work->bit changes to -1 while
   work->func() runs).

3. In unwind_deferred_cancel(), work->bit is read outside callback_mutex
   without checking for bit < 0 before evaluating BIT(bit) & RESERVED_BITS,
   and written without WRITE_ONCE().

Fix these issues by:
- Reading READ_ONCE(work->bit) into a signed `int` in
  unwind_deferred_request() before checking `bit_nr < 0` and computing
  `BIT(bit_nr)`.
- Reading READ_ONCE(work->bit) once into a signed `int` in
  process_unwind_deferred(), checking `bit >= 0` before calling
  test_bit(), and reusing the local `bit` when updating
  info->cache->unwind_completed.
- Holding callback_mutex before reading work->bit in
  unwind_deferred_cancel(), guarding against `bit < 0` before
  evaluating BIT(bit), and using WRITE_ONCE(work->bit, -1).

Fixes: 357eda2d7450 ("unwind deferred: Use SRCU unwind_deferred_task_work()")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
 kernel/unwind/deferred.c | 23 +++++++++++++----------
 1 file changed, 13 insertions(+), 10 deletions(-)

diff --git a/kernel/unwind/deferred.c b/kernel/unwind/deferred.c
index 5bea47314..fe5f03c61 100644
--- a/kernel/unwind/deferred.c
+++ b/kernel/unwind/deferred.c
@@ -176,10 +176,12 @@ static void process_unwind_deferred(struct task_struct *task)
 	guard(srcu)(&unwind_srcu);
 	list_for_each_entry_srcu(work, &callbacks, list,
 				 srcu_read_lock_held(&unwind_srcu)) {
-		if (test_bit(work->bit, &bits)) {
+		int bit = READ_ONCE(work->bit);
+
+		if (bit >= 0 && test_bit(bit, &bits)) {
 			work->func(work, &trace, cookie);
 			if (info->cache)
-				info->cache->unwind_completed |= BIT(work->bit);
+				info->cache->unwind_completed |= BIT(bit);
 		}
 	}
 }
@@ -232,7 +234,7 @@ int unwind_deferred_request(struct unwind_work *work, u64 *cookie)
 	int twa_mode = TWA_RESUME;
 	unsigned long old, bits;
 	unsigned long bit;
-	int ret;
+	int bit_nr, ret;
 
 	*cookie = 0;
 
@@ -252,12 +254,12 @@ int unwind_deferred_request(struct unwind_work *work, u64 *cookie)
 	}
 
 	/* Do not allow cancelled works to request again */
-	bit = READ_ONCE(work->bit);
-	if (WARN_ON_ONCE(bit < 0))
+	bit_nr = READ_ONCE(work->bit);
+	if (WARN_ON_ONCE(bit_nr < 0))
 		return -EINVAL;
 
 	/* Only need the mask now */
-	bit = BIT(bit);
+	bit = BIT(bit_nr);
 
 	guard(irqsave)();
 
@@ -303,17 +305,18 @@ void unwind_deferred_cancel(struct unwind_work *work)
 	if (!work)
 		return;
 
+	guard(mutex)(&callback_mutex);
+
 	bit = work->bit;
 
-	/* No work should be using a reserved bit */
-	if (WARN_ON_ONCE(BIT(bit) & RESERVED_BITS))
+	/* No work should be cancelled twice or using a reserved bit */
+	if (WARN_ON_ONCE(bit < 0 || (BIT(bit) & RESERVED_BITS)))
 		return;
 
-	guard(mutex)(&callback_mutex);
 	list_del_rcu(&work->list);
 
 	/* Do not allow any more requests and prevent callbacks */
-	work->bit = -1;
+	WRITE_ONCE(work->bit, -1);
 
 	__clear_bit(bit, &unwind_mask);
 

-- 
2.56.1

