From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 17:51:38 +0300
Subject: [PATCH 2/2] unwind: Fix return value truncation in
 unwind_deferred_request()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-fix-unwind-deferred-bit-handling-v1-2-5b39ef9cb7c7@gmail.com>
References: <20261227-fix-unwind-deferred-bit-handling-v1-0-5b39ef9cb7c7@gmail.com>
In-Reply-To: <20261227-fix-unwind-deferred-bit-handling-v1-0-5b39ef9cb7c7@gmail.com>
To: Josh Poimboeuf <jpoimboe@kernel.org>, 
 Steven Rostedt <rostedt@goodmis.org>
Cc: linux-kernel@vger.kernel.org, Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383098; l=1667;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=4Fn412uUFJOzs7wBJTs5mWfxLJDspwPode8OTfEUjtY=;
 b=Gb9HgnscVoeIPEljaznBDh9fIoCIfwvQ6oZdDYNm6VsvziD104mXpRzZfjponKp/UCUHuFD6Y
 mDpX6bc2znyD4TzIOnun24iMpVbD61mfRvKK2Q3s+1xyS+cypORWiB4
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

unwind_deferred_request() is documented to return 0 when a callback was
successfully queued, 1 when it is already pending or executed, and a
negative error code on failure.

However, when the atomic_long_fetch_or() fast path detects that either
UNWIND_PENDING or `bit` was already set, it returns `old & bit`
directly. Both `old` and `bit` are `unsigned long`, while the function
returns `int`:

- For work->bit == 31, `old & bit` is 0x80000000UL, which converts to
  INT_MIN (negative), causing callers such as perf to misinterpret a
  pending request as an error.
- For work->bit >= 32 on 64-bit architectures, `old & bit` truncates to
  0 when converted to `int`, returning 0 instead of 1.
- For work->bit in 2..30, it returns the raw bitmask rather than 1.

Normalize the return value with `!!(old & bit)` so it consistently
returns 0 or 1, matching the early `if (old & bit) return 1;` check and
the documented return contract.

Fixes: be3d526a5b34 ("unwind deferred: Use bitmask to determine which callbacks to call")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
 kernel/unwind/deferred.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/kernel/unwind/deferred.c b/kernel/unwind/deferred.c
index fe5f03c61..e70de126b 100644
--- a/kernel/unwind/deferred.c
+++ b/kernel/unwind/deferred.c
@@ -285,7 +285,7 @@ int unwind_deferred_request(struct unwind_work *work, u64 *cookie)
 		 * have also set pending and queued a callback.
 		 */
 		WARN_ON_ONCE(!(old & UNWIND_PENDING));
-		return old & bit;
+		return !!(old & bit);
 	}
 
 	/* The work has been claimed, now schedule it. */

-- 
2.56.1

