From: Bin Luo <luob87709@gmail.com>
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: Bart Van Assche <bvanassche@acm.org>, 
 Douglas Gilbert <dgilbert@interlog.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2 1/2] scsi: scsi_debug: Fix UAF in target fail_reset
 debugfs
Date: Thu, 17 Dec 2026 11:37:48 +0800
Message-ID: <20261217033747.496-2-luob87709@gmail.com>
In-Reply-To: <20261217033747.496-1-luob87709@gmail.com>
References: <20261217033747.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797478667; l=3893;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=HhUVsH0mp/GnRMvSW0FaWMLqDnS/QV6Hl1m1HM676J0=;
 b=c4Y9yUC9ZvSqqa5aVrw9UDck2pSJ4Teq00Jg6EiLK5uHkNDBIu11LVf9qGtXwMIeKGU9DhLwq
 6hBRtRPLdFsBfEVoo97LDmF51mcSMFn9U64VHL52LiCK5Hc4IqXxbYn
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

sdebug_target_alloc() stores the struct scsi_target pointer in the
fail_reset debugfs file's inode->i_private.  When a target is torn down,
sdebug_target_destroy() runs under shost->host_lock and therefore defers
debugfs_remove(targetip->debugfs_entry) and kfree(targetip) to an
asynchronous work item (sdebug_tartget_cleanup_async()).  However,
scsi_target_destroy() frees struct scsi_target as soon as
sdebug_target_destroy() returns, while fail_reset is still visible and
can be concurrently opened, read, or written.

A concurrent read or write to fail_reset then dereferences the freed
starget->hostdata pointer, triggering a slab-use-after-free:

  BUG: KASAN: slab-use-after-free in sdebug_target_reset_fail_write+0xb1/0xd0
  Read of size 8 at addr ...
  Allocated by task ...:
   scsi_alloc_target+0x120/0x9d0
  Freed by task ...:
   scsi_target_dev_release+0x60/0x70

Pass targetip directly as inode->i_private instead of starget, and use
READ_ONCE()/WRITE_ONCE() for targetip->reset_fail.  Because
sdebug_tartget_cleanup_async() removes targetip->debugfs_entry via
debugfs_remove() before kfree(targetip), debugfs waits for all active
fail_reset readers and writers to finish before targetip is freed, and
the debugfs handlers no longer dereference starget.

Fixes: f084fe52c640 ("scsi: scsi_debug: Add debugfs interface to fail target reset")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/scsi/scsi_debug.c | 30 +++++++++++++-----------------
 1 file changed, 13 insertions(+), 17 deletions(-)

diff --git a/drivers/scsi/scsi_debug.c b/drivers/scsi/scsi_debug.c
index c5c4312..1a65cee 100644
--- a/drivers/scsi/scsi_debug.c
+++ b/drivers/scsi/scsi_debug.c
@@ -1257,12 +1257,9 @@ static const struct file_operations sdebug_corrupt_fops = {
 
 static int sdebug_target_reset_fail_show(struct seq_file *m, void *p)
 {
-	struct scsi_target *starget = (struct scsi_target *)m->private;
-	struct sdebug_target_info *targetip =
-		(struct sdebug_target_info *)starget->hostdata;
+	struct sdebug_target_info *targetip = m->private;
 
-	if (targetip)
-		seq_printf(m, "%c\n", targetip->reset_fail ? 'Y' : 'N');
+	seq_printf(m, "%c\n", READ_ONCE(targetip->reset_fail) ? 'Y' : 'N');
 
 	return 0;
 }
@@ -1275,17 +1272,16 @@ static int sdebug_target_reset_fail_open(struct inode *inode, struct file *file)
 static ssize_t sdebug_target_reset_fail_write(struct file *file,
 		const char __user *ubuf, size_t count, loff_t *ppos)
 {
+	struct sdebug_target_info *targetip = file->f_inode->i_private;
+	bool val;
 	int ret;
-	struct scsi_target *starget =
-		(struct scsi_target *)file->f_inode->i_private;
-	struct sdebug_target_info *targetip =
-		(struct sdebug_target_info *)starget->hostdata;
 
-	if (targetip) {
-		ret = kstrtobool_from_user(ubuf, count, &targetip->reset_fail);
-		return ret < 0 ? ret : count;
-	}
-	return -ENODEV;
+	ret = kstrtobool_from_user(ubuf, count, &val);
+	if (ret < 0)
+		return ret;
+
+	WRITE_ONCE(targetip->reset_fail, val);
+	return count;
 }
 
 static const struct file_operations sdebug_target_reset_fail_fops = {
@@ -1308,8 +1304,8 @@ static int sdebug_target_alloc(struct scsi_target *starget)
 	targetip->debugfs_entry = debugfs_create_dir(dev_name(&starget->dev),
 				sdebug_debugfs_root);
 
-	debugfs_create_file("fail_reset", 0600, targetip->debugfs_entry, starget,
-				&sdebug_target_reset_fail_fops);
+	debugfs_create_file("fail_reset", 0600, targetip->debugfs_entry,
+			    targetip, &sdebug_target_reset_fail_fops);
 
 	starget->hostdata = targetip;
 
@@ -7295,7 +7291,7 @@ static int sdebug_fail_target_reset(struct scsi_cmnd *cmnd)
 		(struct sdebug_target_info *)starget->hostdata;
 
 	if (targetip)
-		return targetip->reset_fail;
+		return READ_ONCE(targetip->reset_fail);
 
 	return 0;
 }
-- 
2.43.0


