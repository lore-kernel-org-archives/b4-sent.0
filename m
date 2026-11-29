From: Christopher Lusk <clusk@northecho.dev>
Date: Sat, 28 Nov 2026 23:37:35 -0500
Subject: [PATCH] ext4: do not report interrupted truncate as filesystem
 error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-b4-ext4-eintr-v1-1-dc38ab39d1e7@northecho.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MwQmEMBAF0FaGf3bAhGw2phXxoGZc5xIlkUUQe
 xd8BbwLVYpKRaQLRf5adcuIZBrCvI75J6wJkWBb642xgSfHch6ORfNROIWvT93igv14NIS9yKL
 n+/XDfT+qtTbPXwAAAA==
X-Change-ID: 20261128-b4-ext4-eintr-d876d9f48256
To: Theodore Ts'o <tytso@mit.edu>
Cc: Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, linux-ext4@vger.kernel.org, 
 Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795927056; l=1984;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=cgWFKxM42IhWnHwwXuHwp7OymtM3VGB9erlqWixPDmw=;
 b=QlWjpWzLxivcmoNlrWRzqbQQwC26F5UV288BJdgIrdmDcV2jvR1o6bNeHES5rYuci6kmXIKW5
 /m+MDvU6cSjDC35PQS1iTjUxCa0Gv3hKfM35NZCHWlNFT5+ddS4+Olp
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A fatal signal can interrupt the buffered iomap truncate-up path with
-EINTR. ext4_setattr() then routes that transient error through
ext4_std_error(), which sets the filesystem error flag and can remount
a healthy filesystem read-only with errors=remount-ro.

Ignore the interrupted error only while a fatal signal is pending, so
real -EINTR errors are still reported.

Found by LLM-driven ext4 concurrency testing.

Fixes: 68738d77ce86 ("ext4: implement partial block zero range path using iomap")
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
Tested in a 2-CPU network-less KVM lab on v7.4-rc4, both KASAN and
non-KASAN. The stock kernel reproduced ext4_setattr:7161 with error 4
and an emergency read-only remount in 3/3 runs; the patched kernel was
clean in 3/3 runs. e2fsck was not rerun after the fixed validation, and
no other buffered_iomap configurations were tested.

Drafted with LLM assistance; I reviewed, tested and edited it.
---
 fs/ext4/super.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/ext4/super.c b/fs/ext4/super.c
index 880f664d6c04..112dfae7a738 100644
--- a/fs/ext4/super.c
+++ b/fs/ext4/super.c
@@ -43,6 +43,7 @@
 #include <linux/iversion.h>
 #include <linux/unicode.h>
 #include <linux/part_stat.h>
+#include <linux/sched/signal.h>
 #include <linux/kthread.h>
 #include <linux/freezer.h>
 #include <linux/fsnotify.h>
@@ -1022,6 +1023,9 @@ void __ext4_std_error(struct super_block *sb, const char *function,
 	if (errno == -EROFS && journal_current_handle() == NULL && sb_rdonly(sb))
 		return;
 
+	if (errno == -EINTR && fatal_signal_pending(current))
+		return;
+
 	if (ext4_error_ratelimit(sb)) {
 		errstr = ext4_decode_error(sb, errno, nbuf);
 		printk(KERN_CRIT "EXT4-fs error (device %s) in %s:%d: %s\n",

---
base-commit: aceadbccd428fb8e6593b27a3091d961f80225d1
change-id: 20261128-b4-ext4-eintr-d876d9f48256

Best regards,
-- 
Christopher Lusk <clusk@northecho.dev>

