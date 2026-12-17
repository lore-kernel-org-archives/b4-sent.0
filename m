From: Bin Luo <luob87709@gmail.com>
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: Bart Van Assche <bvanassche@acm.org>, 
 Douglas Gilbert <dgilbert@interlog.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH v2 0/2] scsi: scsi_debug: Fix debugfs fail_reset UAF and
 missing .owner
Date: Thu, 17 Dec 2026 11:37:47 +0800
Message-ID: <20261217033747.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797478667; l=971;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=2rxC+WSE6r65kef3dlp2nBqmqJUud9PiqdYaKSdXBjs=;
 b=ty94t/6GxRj4/p1H0dRhQrFTo5InxeYBDJBFz98UPPKSLb+wcg36DpRA4v0auvvmX4EmVXv86
 8ukC37ZkoLrBRQ2L3A6lBM0ElhuIY8NpLpp2qDgUW51zGqTJOEJTQnY
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes debugfs lifetime issues in scsi_debug:

- Patch 1 fixes the slab-use-after-free in the target fail_reset debugfs
  handler by passing targetip directly as inode->i_private and accessing
  targetip->reset_fail with READ_ONCE()/WRITE_ONCE().
- Patch 2 sets .owner = THIS_MODULE on sdebug_error_fops,
  sdebug_corrupt_fops, and sdebug_target_reset_fail_fops.

Changes in v2:
- Split into a 2-patch series and added Patch 2 to set .owner = THIS_MODULE
  on the three debugfs file_operations structs, as suggested by Bart Van Assche.
- Re-tested with W=1, checkpatch --strict, and QEMU KVM (KASAN + PROVE_LOCKING
  + DEBUG_OBJECTS) regression testing.

Bin Luo (2):
  scsi: scsi_debug: Fix UAF in target fail_reset debugfs
  scsi: scsi_debug: Set .owner = THIS_MODULE on debugfs file_operations

 drivers/scsi/scsi_debug.c | 33 ++++++++++++++++-----------------
 1 file changed, 16 insertions(+), 17 deletions(-)

-- 
2.43.0


