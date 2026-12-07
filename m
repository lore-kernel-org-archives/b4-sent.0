From: Mostafa Amin <mostafa.amin@windriver.com>
Date: Sun, 06 Dec 2026 22:08:17 -0500
Subject: [PATCH] nvme-fabrics: drop nvmf_dev_mutex in nvmf_dev_show() to
 avoid deadlock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-fix-krn-2026-0010-v1-1-2b3188ac1d78@windriver.com>
X-B4-Tracking: v=1; b=H4sIACAjFmsC/x2MUQqAIBAFryL73cIqYdhVoo/QtZbAQiEC6e5Zn
 /OYNxUKZ+ECo6qQ+ZIiR2qgOwV+W9LKKKExGDJWG7IY5cY9J/wGJNKEto+D80NwkRy035m5SX9
 zmp/nBRjpCIFjAAAA
To: Keith Busch <kbusch@kernel.org>, Jens Axboe <axboe@kernel.dk>, 
 Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Armen Baloyan <armenx.baloyan@intel.com>, Ming Lin <ming.l@ssi.samsung.com>, 
 Jay Freyensee <james.p.freyensee@intel.com>
Cc: linux-nvme@lists.infradead.org, linux-kernel@vger.kernel.org, 
 syzbot+2398b0f6924a70b7de12@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Mostafa Amin <mostafa.amin@windriver.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796612898; l=6026;
 i=mostafa.amin@windriver.com; s=20261126; h=from:subject:message-id;
 bh=FNwAJT8TuZ6O3AS5uipw8Z7XRfolRYTnzqR/CyruzRw=;
 b=jrgxiTRDoKgaL6BxxYoYgqGmGacu9iflP9sjb7YTbS6dADvHJky4e3ORXClPV45rS0clWHFDU
 anyfqxEB92+Ann3WrG8+BxY6USAwVtcW4jfN4x/3+YBpj6l4CxXi1ci
X-Developer-Key: i=mostafa.amin@windriver.com; a=ed25519;
 pk=miyC6GYBn9SqytJ6Cgwe1MLT98rhnwuFEIO8ErmAetY=
X-Endpoint-Received: by B4 Relay for mostafa.amin@windriver.com/20261126 with auth_id=1656
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

syzbot reported a circular locking dependency involving nvmf_dev_mutex,
sockfs inode_lock, generic netlink cb_lock, IMA iint->mutex, and
seq_file->lock (&p->lock):

  CPU0 (write /dev/nvme-fabrics)    CPU1 (read /dev/nvme-fabrics + IMA)
  ------------------------------    -----------------------------------
  nvmf_dev_write()                  seq_read_iter()
    mutex_lock(&nvmf_dev_mutex)       mutex_lock(&p->lock)
    nvmf_create_ctrl()                nvmf_dev_show()
      nvme_tcp_create_ctrl()            mutex_lock(&nvmf_dev_mutex)
        nvme_tcp_alloc_queue()
          __fput_sync(sock->file)   /* coupled via IMA FILE_CHECK:
            __sock_release()         *   sockfs inode_lock -> cb_lock
              inode_lock(inode)      *   -> iint->mutex -> &p->lock
                                     */

Because seq_open() shares a single lockdep class (&p->lock) across
seq_file instances, acquiring nvmf_dev_mutex inside nvmf_dev_show()
orders nvmf_dev_mutex below seq_file->lock and every lock that reads a
seq_file (such as IMA measuring a sysfs or tracefs file during firmware
loading), while nvmf_dev_write() holds nvmf_dev_mutex across
nvmf_create_ctrl() (which creates and tears down transport sockets,
sysfs attributes, and queues). Holding nvmf_dev_mutex in nvmf_dev_show()
also stalls readers of /dev/nvme-fabrics behind unrelated slow or
timing-out connect attempts.

nvmf_dev_mutex is still needed in nvmf_dev_write() to serialize global
controller creation (preserving the !duplicate_connect check across
transports) and to ensure seq_file->private transitions at most once
from NULL to a live struct nvme_ctrl pointer per open file. However,
nvmf_dev_show() does not need nvmf_dev_mutex: VFS keeps the open struct
file pinned for the duration of read(), so nvmf_dev_release() cannot
drop the controller reference until all nvmf_dev_show() calls finish,
and ctrl->instance is immutable after nvme_init_ctrl().

Publish seq_file->private in nvmf_dev_write() with smp_store_release()
and read it in nvmf_dev_show() with smp_load_acquire(), using
READ_ONCE() for ctrl->cntlid in case a concurrent controller reconnect
updates it. Removing nvmf_dev_mutex from nvmf_dev_show() leaves
nvmf_dev_mutex with no outer lock dependencies and breaks the cycle.

Fixes: 07bfcd09a288 ("nvme-fabrics: add a generic NVMe over Fabrics library")
Reported-by: syzbot+2398b0f6924a70b7de12@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=2398b0f6924a70b7de12
Cc: stable@vger.kernel.org
Signed-off-by: Mostafa Amin <mostafa.amin@windriver.com>
---
Note: this also resolves the reverse-ordered sister syzbot report
"possible deadlock in nvmf_dev_show"
(https://syzkaller.appspot.com/bug?extid=0e8964254f19d55e5679).

Tested on v7.4-rc5 (x86_64 QEMU/KVM, 4 vCPUs, CONFIG_PROVE_LOCKING=y,
CONFIG_KASAN=y, CONFIG_UBSAN=y, CONFIG_DEBUG_ATOMIC_SLEEP=y,
CONFIG_DEBUG_KMEMLEAK=y, CONFIG_NVME_FABRICS=y, CONFIG_NVME_TCP=y,
CONFIG_NVME_TARGET_LOOP=y, CONFIG_CFG80211=y, CONFIG_IMA=y,
CONFIG_IMA_WRITE_POLICY=y, panic_on_warn=1):
  - Deterministic C reproducer (read /dev/nvme-fabrics + IMA FILE_CHECK
    on sysfs/tracefs + NL80211_CMD_RELOAD_REGDB + netlink close +
    /dev/nvme-fabrics failed TCP connect): 3/3 crashes before fix, 0/10
    crashes after fix, and 3/3 crashes with fix reverted.
  - /dev/nvme-fabrics functional & concurrency suite (pre-write token
    listing, TCP connect failure cleanup, live nvme-loop connect +
    post-write read + sequential/concurrent shared-fd duplicate write
    returning -EINVAL, 4-thread read vs write publish stress, and
    reverse-order IMA/nl80211/nvmf_dev_show lockdep check): 1/1 crash
    before fix, 0/5 crashes (all subtests passing) after fix, plus 0/5
    KCSAN data races on nvmf_* under CONFIG_KCSAN=y (kcsan.skip_watch=200).
  - Unmodified syzbot C reproducer (200-fork /dev/nvme-fabrics exit race
    with IMA FILE_CHECK + NL80211_CMD_RELOAD_REGDB): 0/3 crashes after
    fix.
  - W=1 builds of drivers/nvme/host/ on x86_64 debug (GCC), x86_64
    allmodconfig CONFIG_NVME_FABRICS=m (GCC), x86_64 (Clang 18.1.3), and
    arm64 cross-build (Clang 18.1.3), plus sparse (C=2) and
    checkpatch.pl --strict: 0 new warnings, 0 sparse findings, 0
    checkpatch warnings/checks.

Not tested: physical NVMe-oF RDMA/FC fabric hardware, non-x86_64 runtime,
Clang >= 23 CONFIG_WARN_CONTEXT_ANALYSIS (host has Clang 18.1.3),
smatch/coccinelle (not installed on test host).
---
 drivers/nvme/host/fabrics.c | 17 +++++++++--------
 1 file changed, 9 insertions(+), 8 deletions(-)

diff --git a/drivers/nvme/host/fabrics.c b/drivers/nvme/host/fabrics.c
index 5ed91557f070..4a59d8e34254 100644
--- a/drivers/nvme/host/fabrics.c
+++ b/drivers/nvme/host/fabrics.c
@@ -1423,7 +1423,8 @@ static ssize_t nvmf_dev_write(struct file *file, const char __user *ubuf,
 		goto out_unlock;
 	}
 
-	seq_file->private = ctrl;
+	/* Publish ctrl initialization before setting seq_file->private. */
+	smp_store_release(&seq_file->private, ctrl);
 
 out_unlock:
 	mutex_unlock(&nvmf_dev_mutex);
@@ -1455,18 +1456,18 @@ static int nvmf_dev_show(struct seq_file *seq_file, void *private)
 {
 	struct nvme_ctrl *ctrl;
 
-	mutex_lock(&nvmf_dev_mutex);
-	ctrl = seq_file->private;
+	/*
+	 * Pair with smp_store_release() in nvmf_dev_write().  Once published,
+	 * ctrl stays valid until nvmf_dev_release() after all readers finish.
+	 */
+	ctrl = smp_load_acquire(&seq_file->private);
 	if (!ctrl) {
 		__nvmf_concat_opt_tokens(seq_file);
-		goto out_unlock;
+		return 0;
 	}
 
 	seq_printf(seq_file, "instance=%d,cntlid=%d\n",
-			ctrl->instance, ctrl->cntlid);
-
-out_unlock:
-	mutex_unlock(&nvmf_dev_mutex);
+		   ctrl->instance, READ_ONCE(ctrl->cntlid));
 	return 0;
 }
 

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261206-fix-krn-2026-0010-64f79c7d9f09

Best regards,
-- 
Mostafa Amin <mostafa.amin@windriver.com>

