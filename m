From: Bin Luo <luob87709@gmail.com>
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: Bart Van Assche <bvanassche@acm.org>, 
 Douglas Gilbert <dgilbert@interlog.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2 2/2] scsi: scsi_debug: Set .owner = THIS_MODULE on
 debugfs file_operations
Date: Thu, 17 Dec 2026 11:37:49 +0800
Message-ID: <20261217033747.496-3-luob87709@gmail.com>
In-Reply-To: <20261217033747.496-1-luob87709@gmail.com>
References: <20261217033747.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797478667; l=1747;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iQcw8M1Yvg4oo85oy0+wWAcuMl660JPUp161rNaOY68=;
 b=zeMgjs/EUW1FoNthB63s/DoitkWLFny37jDJJiRwXbwvv2pLosdUHeufbiwevFhiBlX9sqBzB
 Uk93jxdry1OAjqk+GaULaTcJjL8LgxE7C97CeEJ7qwK6kyRXI4d2UWP
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

sdebug_error_fops, sdebug_corrupt_fops, and
sdebug_target_reset_fail_fops do not set .owner = THIS_MODULE.  Without
an owner, debugfs cannot pin the scsi_debug module while one of these
debugfs files is open, allowing the module to be unloaded while a file
operation is still in progress or still holds open file references.

Set .owner = THIS_MODULE on all three debugfs file_operations structures.

Fixes: a9996d722b11 ("scsi: scsi_debug: Add interface to manage error injection for a single device")
Fixes: f084fe52c640 ("scsi: scsi_debug: Add debugfs interface to fail target reset")
Fixes: a09d77bcbe22 ("scsi: scsi_debug: Add support to corrupt data and/or reftag")
Cc: stable@vger.kernel.org
Suggested-by: Bart Van Assche <bvanassche@acm.org>
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/scsi/scsi_debug.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/scsi/scsi_debug.c b/drivers/scsi/scsi_debug.c
index 1a65cee..a5d4e9f 100644
--- a/drivers/scsi/scsi_debug.c
+++ b/drivers/scsi/scsi_debug.c
@@ -1160,6 +1160,7 @@ out_error:
 }
 
 static const struct file_operations sdebug_error_fops = {
+	.owner	= THIS_MODULE,
 	.open	= sdebug_error_open,
 	.read	= seq_read,
 	.write	= sdebug_error_write,
@@ -1252,6 +1253,7 @@ out_free_buf:
 }
 
 static const struct file_operations sdebug_corrupt_fops = {
+	.owner		= THIS_MODULE,
 	.write		= sdebug_corrupt_write,
 };
 
@@ -1285,6 +1287,7 @@ static ssize_t sdebug_target_reset_fail_write(struct file *file,
 }
 
 static const struct file_operations sdebug_target_reset_fail_fops = {
+	.owner	= THIS_MODULE,
 	.open	= sdebug_target_reset_fail_open,
 	.read	= seq_read,
 	.write	= sdebug_target_reset_fail_write,
-- 
2.43.0


