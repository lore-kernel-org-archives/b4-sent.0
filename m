From: Bin Luo <luob87709@gmail.com>
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: Douglas Gilbert <dgilbert@interlog.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] scsi: scsi_debug: Fix UAF in target fail_reset debugfs
Date: Wed, 16 Dec 2026 14:45:15 +0800
Message-ID: <20261216064515.380-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797403515; l=4300;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=i4G2vMh5E2AFozzBcIm/46a/6OkuoglKwN76nCoTG0g=;
 b=n06Fr3UtIcJkVZ+dIztKx73VCmZ/B+UP5jwmYdn6p2s+ReaGROzcOeXs+EAl7fBkaLNdGpm9E
 HGieguPloB3AMBgD+fYvrOhjTBWgr3pr4wXSyLrvRrfVO/PdrbVKGxi
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

sdebug_target_alloc() creates the per-target debugfs file "fail_reset"
with starget stored in inode->i_private, and both
sdebug_target_reset_fail_show() and sdebug_target_reset_fail_write()
dereference starget->hostdata to locate targetip.

When a SCSI target is torn down, scsi_target_destroy() calls
sdebug_target_destroy() under shost->host_lock.  Because debugfs_remove()
may sleep, sdebug_target_destroy() schedules sdebug_tartget_cleanup_async()
on sdebug_async_domain and returns immediately.  scsi_target_destroy() then
releases host_lock and calls put_device(&starget->dev), freeing starget in
scsi_target_dev_release() before sdebug_tartget_cleanup_async() removes the
debugfs entry.

Concurrent reads or writes on
/sys/kernel/debug/scsi_debug/target*/fail_reset in that window pass
debugfs_file_get() and dereference the freed starget:

  BUG: KASAN: slab-use-after-free in sdebug_target_reset_fail_write+0xb1/0xd0
  Read of size 8 at addr ffff88800f073508 by task scsi_debug_uaf_/95
   sdebug_target_reset_fail_write+0xb1/0xd0
   full_proxy_write+0x107/0x170
   vfs_write+0x212/0x1040
  Allocated by task 94:
   scsi_alloc_target+0x110/0xa40
  Freed by task 94:
   scsi_target_dev_release+0x31/0x50
   scsi_forget_host+0x3d/0x170
   scsi_remove_host+0xcc/0x2a0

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


