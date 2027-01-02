From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 05:57:34 -0600
Subject: [PATCH] futex: avoid redundant hash allocations while resize is
 pending
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-futex-phash-skip-redundant-alloc-v1-1-d959c7e7ab07@gmail.com>
X-B4-Tracking: v=1; b=H4sIAC3mOGsC/x3NQQqDMBBA0avIrB2IgzWlVykuYjKaoRJDRosg3
 r2hy7f5/wLlIqzwai4o/BWVLVV0bQM+urQwSqgGMmRNZwjnY+cTc3QaUT+SsXA4UnBpR7eum0c
 7PPonTVNvyUPN5MKznP/Fe7zvH4vCTOdyAAAA
To: tglx@kernel.org, mingo@redhat.com, peterz@infradead.org
Cc: andrealmeid@igalia.com, linux-kernel@vger.kernel.org, 
 dvhart@infradead.org, bigeasy@linutronix.de, dave@stgolabs.net, 
 Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891053; l=2999;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=79UBdn8jzPaRrVgxoTE4WgE/D2uq/s7aoUAdZyEvmnA=;
 b=vE69/C8XpzquARYDjVVKmAtLZOcEgsz1E4j8Wo0ypI5BwZuCjY9Rr2AlKBQ6Cy4eQrgSe0rxc
 l6qSJkQvs6KADJ7aewaDRLN5rxueKJa3pypwIHHAcqBHKLW3cHV5fLR
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

During thread creation bursts (e.g. spawning a thread pool via
pthread_create()), copy_process() calls futex_hash_allocate_default()
on every clone().

Once a resize is initiated, the replacement table stays parked in
mm->futex.phash.hash_new until the old hash finishes its RCU grace
period and reference count drain, while mm->futex.phash.hash still
points to the smaller table. Every subsequent clone() during that grace
period sees current_buckets < buckets in futex_hash_allocate_default(),
enters futex_hash_allocate(), allocates a full futex_private_hash via
kvzalloc_flex(), initializes all hash bucket spinlocks, acquires
mm->futex.phash.lock, finds that hash_new is already at least as large
(or custom), and immediately discards the newly allocated table via
kvfree().

For automatic (!custom) resizes once a hash already exists, check
mm->futex.phash.hash and mm->futex.phash.hash_new under
mm->futex.phash.lock before calling kvzalloc_flex(). If an existing or
already-pending hash already satisfies the requested slot count (or is
custom / global-hash), attempt to complete the pending pivot via
__futex_pivot_hash() and return 0 without allocating or freeing a
throwaway table.

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 64 vCPU,
CONFIG_FUTEX_PRIVATE_HASH=y, CONFIG_PROVE_LOCKING=y, 0 warnings)
spawning 256 threads in a burst across 5 fresh processes (verified
final hash size 256 via PR_FUTEX_HASH_GET_SLOTS):

  Pair 1: 157.85 ms -> 126.50 ms (-19.9%, 1.25x faster)
  Pair 2: 130.53 ms -> 107.89 ms (-17.3%, 1.21x faster)

Compiled with W=1 (0 warnings) for both CONFIG_FUTEX_PRIVATE_HASH=y
and CONFIG_FUTEX_PRIVATE_HASH=n.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
 kernel/futex/core.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/kernel/futex/core.c b/kernel/futex/core.c
index adf512aa9..5b76e36cc 100644
--- a/kernel/futex/core.c
+++ b/kernel/futex/core.c
@@ -1896,6 +1896,26 @@ static int futex_hash_allocate(unsigned int hash_slots, unsigned int flags)
 		}
 	}
 
+	if (!custom && rcu_access_pointer(mm->futex.phash.hash)) {
+		scoped_guard(mutex, &mm->futex.phash.lock) {
+			struct futex_private_hash *cur, *new;
+
+			cur = rcu_dereference_protected(mm->futex.phash.hash,
+							lockdep_is_held(&mm->futex.phash.lock));
+			if (cur && (cur->custom || !cur->hash_mask ||
+				    cur->hash_mask + 1 >= hash_slots))
+				return 0;
+
+			new = mm->futex.phash.hash_new;
+			if (new && (new->custom || !new->hash_mask ||
+				    new->hash_mask + 1 >= hash_slots)) {
+				mm->futex.phash.hash_new = NULL;
+				__futex_pivot_hash(mm, new);
+				return 0;
+			}
+		}
+	}
+
 	if (!mm->futex.phash.ref) {
 		unsigned int __percpu *ref = alloc_percpu(unsigned int);
 

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-futex-phash-skip-redundant-alloc-765482bb472c

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

