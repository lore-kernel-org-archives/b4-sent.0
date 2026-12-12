From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 12 Dec 2026 23:04:40 +0800
Subject: [PATCH] io_uring/bpf-ops: serialize bpf_io_unreg() with ring
 teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-patch-fix-vfs2-iouring-bpf-ops-unreg-v1-1-d73c186f46b0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQ7CIBCF4as0s3YSGSMar2JcUBzouADClMak6
 d3Fdvkt3v9WUK7CCo9hhcqLqOTUYU4D+MmlyCjvbqAzWUOGsLjZTxjki0tQQsmtSoo4loC5KLZ
 UOaJlZ6/GE1/uN+ipUrkv9pvn67C28cN+/rdh2367lpIciAAAAA==
X-Change-ID: 20261212-patch-fix-vfs2-iouring-bpf-ops-unreg-6ea651c2e387
To: Jens Axboe <axboe@kernel.dk>, Pavel Begunkov <asml.silence@gmail.com>
Cc: io-uring@vger.kernel.org, bpf@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797087881; l=6786;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=ZLILoqMu40InYwzJ2/2tFR8nIXbm/4SAg0RiaJ3Hd6w=;
 b=EJ9zHABtBLhaiFeJHCssemgkmP9MS9A6ZKwsSDs+GY1Wi8pDdNSpglb3/WyX9UHc5cegXPxm+
 rlS8n/6SpFgBf2E0e6ht5Xfl/oIUSQxnQ3/Cg+gSNtWo3IS+IUHvoRW
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On !PREEMPT_RT, bpf_io_unreg() can race with io_ring_ctx_free() and hit
a use-after-free on ctx->uring_lock during mutex_unlock().

A mutex must stay allocated until mutex_unlock() has returned.
bpf_io_unreg() holds no reference on the ring and relies on
io_unregister_bpf_ops() to serialize against teardown, unlocking
ctx->uring_lock while still holding io_bpf_ctrl_mutex.  However,
io_unregister_bpf_ops() first takes ctx->uring_lock without
io_bpf_ctrl_mutex and returns early when ctx->bpf_ops is NULL.  If
io_unregister_bpf_ops() contends on ctx->uring_lock while bpf_io_unreg()
holds it, it can acquire the lock as soon as __mutex_unlock_slowpath()
clears lock->owner, observe the cleared ctx->bpf_ops, skip
io_bpf_ctrl_mutex, and free ctx before __mutex_unlock_slowpath()
acquires lock->wait_lock:

    bpf_io_unreg()                    io_ring_ctx_free()
    ==============                    ==================
    mutex_lock(io_bpf_ctrl_mutex)
    mutex_lock(ctx->uring_lock)
    io_eject_bpf(ctx)
                                      io_unregister_bpf_ops(ctx)
                                        mutex_lock(ctx->uring_lock)
                                          lock wait_lock
                                          set MUTEX_FLAG_WAITERS
    mutex_unlock(ctx->uring_lock)
      clear owner
                                          __mutex_trylock() succeeds
                                          unlock wait_lock
                                        ctx->bpf_ops is NULL -> return
                                      ...
                                      kfree(ctx)
      lock wait_lock  <-- UAF

Since commit a905ff43362e ("io_uring: free the ring from an RCU work"),
the RCU grace period runs before io_ring_ctx_free() and the final free
is a plain kfree(ctx), matching the original layout when
io_unregister_bpf_ops() was introduced.

Record on ctx whether BPF ops have ever been installed in a dedicated
sticky flag (under CONFIG_IO_URING_BPF_OPS, packing into existing
padding) and check it in io_unregister_bpf_ops() instead of peeking at
ctx->bpf_ops under ctx->uring_lock.  Since bpf_io_reg() holds a file
reference across io_install_bpf(), any write to ctx->bpf_ops_used
happens before io_ring_ctx_free() runs, so the lockless check is
race-free.  Rings that never installed BPF ops still avoid the global
io_bpf_ctrl_mutex (and now skip ctx->uring_lock as well), while rings
that did install BPF ops always synchronize through io_bpf_ctrl_mutex
so ctx stays alive until bpf_io_unreg() has returned from
mutex_unlock(&ctx->uring_lock).

Cc: stable@vger.kernel.org
Fixes: 98f37634b12b ("io_uring/bpf-ops: implement bpf ops registration")
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
This issue was investigated and the patch drafted with the assistance of
an AI coding assistant, and the change has been reviewed and verified by
the submitter.

Design note:
- A dedicated bool bpf_ops_used packed into existing padding was chosen
  over a bit in ctx->int_flags because ctx->int_flags has lockless
  readers on hot paths (e.g. io_uring_enter(), io_req_complete_post(),
  io_msg_need_remote()), whereas io_install_bpf() writes this state
  under io_bpf_ctrl_mutex and ctx->uring_lock.

Testing:
- Built arm64 kernel with CONFIG_KASAN=y, CONFIG_PROVE_LOCKING=y,
  CONFIG_DEBUG_ATOMIC_SLEEP=y, CONFIG_IO_URING_BPF_OPS=y, and
  CONFIG_PREEMPT_RT disabled (plus W=1 builds of io_uring/bpf-ops.o and
  io_uring/io_uring.o with CONFIG_IO_URING_BPF_OPS=y and =n) and booted
  under QEMU (4 vCPUs).
- Verified with pahole that sizeof(struct io_ring_ctx) remains unchanged
  (2624 bytes, 41 cachelines) under both CONFIG_IO_URING_BPF_OPS=y and
  =n, with bpf_ops_used packed alongside poll_multi_queue in the
  existing padding before iopoll_list.
- Unpatched (axboe/linux.git io_uring-7.4 b24e8943f901): widening the
  __mutex_unlock_slowpath() window after clearing lock->owner with a
  temporary debug delay reproduced BUG: KASAN: slab-use-after-free in
  _raw_spin_lock_irqsave() <- __mutex_unlock_slowpath() <-
  bpf_io_unreg() after io_ring_ctx_free_work() freed ctx.
- Patched: functional checks (BPF ops attach/detach, re-attach, and
  non-BPF rings), 4x100 race iterations with the same temporary delay,
  and 4x500 race iterations on the clean patched kernel passed with
  zero KASAN or lockdep warnings (tainted=0).
- Scope note: runtime testing was performed on arm64 QEMU only; x86_64
  runtime testing, CONFIG_PREEMPT_RT, CONFIG_KCSAN, and the liburing
  test suite were not run.
---
 include/linux/io_uring_types.h |  8 ++++++++
 io_uring/bpf-ops.c             | 14 +++++++-------
 2 files changed, 15 insertions(+), 7 deletions(-)

diff --git a/include/linux/io_uring_types.h b/include/linux/io_uring_types.h
index 7a835113eac3..4e71b367a84b 100644
--- a/include/linux/io_uring_types.h
+++ b/include/linux/io_uring_types.h
@@ -379,6 +379,14 @@ struct io_ring_ctx {
 		 */
 		atomic_t		cancel_seq;
 
+#ifdef CONFIG_IO_URING_BPF_OPS
+		/*
+		 * Sticky flag set once BPF ops are installed; placed here to
+		 * reuse the padding hole before ->iopoll_list.
+		 */
+		bool			bpf_ops_used;
+#endif
+
 		/*
 		 * ->iopoll_list is protected by the ctx->uring_lock for
 		 * io_uring instances that don't use IORING_SETUP_SQPOLL.
diff --git a/io_uring/bpf-ops.c b/io_uring/bpf-ops.c
index 419a515a3a0d..98771f85e900 100644
--- a/io_uring/bpf-ops.c
+++ b/io_uring/bpf-ops.c
@@ -198,6 +198,7 @@ static int io_install_bpf(struct io_ring_ctx *ctx, struct io_uring_bpf_ops *ops,
 	ops->priv = ctx;
 	ops->link = link;
 	ctx->bpf_ops = ops;
+	ctx->bpf_ops_used = true;
 	ctx->loop_step = ops->loop_step;
 	return 0;
 }
@@ -259,14 +260,13 @@ static void bpf_io_unreg(void *kdata, struct bpf_link *link)
 void io_unregister_bpf_ops(struct io_ring_ctx *ctx)
 {
 	/*
-	 * ->bpf_ops is write protected by io_bpf_ctrl_mutex and uring_lock,
-	 * and read protected by either. Try to avoid taking the global lock
-	 * for rings that never had any bpf installed.
+	 * Avoid taking the global lock for rings that never had any bpf
+	 * installed. Once bpf ops have been installed, always synchronize
+	 * through io_bpf_ctrl_mutex so ctx cannot be freed while
+	 * bpf_io_unreg() is still unlocking ctx->uring_lock.
 	 */
-	scoped_guard(mutex, &ctx->uring_lock) {
-		if (!ctx->bpf_ops)
-			return;
-	}
+	if (!ctx->bpf_ops_used)
+		return;
 
 	guard(mutex)(&io_bpf_ctrl_mutex);
 	guard(mutex)(&ctx->uring_lock);

---
base-commit: b24e8943f90105a06677ab3c187ee8f93a4f2183
change-id: 20261212-patch-fix-vfs2-iouring-bpf-ops-unreg-6ea651c2e387

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

