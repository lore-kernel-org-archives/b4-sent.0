From: Paul Evans <pevans@redhat.com>
Date: Tue, 15 Dec 2026 15:21:37 +0000
Subject: [PATCH] scsi: scsi_debug: Check the device type for
 single-definition opcodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-scsi-debug-devsel-v1-1-fa6c49022506@redhat.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAIBAAvxJ7TmjNgvpKdDBbbSEsXIpA+nvSZ
 WAOMxmEEpPAWGVIdLPwEYtgXYHbbAykeC0OutE9auyUOGG10nKFwltoV9Q6gx5ba9wApTsTeX7
 +5zS/7wc8CIECYwAAAA==
X-Change-ID: 20261215-scsi-debug-devsel-e3c41f13a4c9
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>, 
 =?utf-8?q?Kai_M=C3=A4kisara?= <Kai.Makisara@kolumbus.fi>
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Paul Evans <pevans@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797348108; l=3769;
 i=pevans@redhat.com; s=20261215; h=from:subject:message-id;
 bh=wikaaLo2zimgEuPudvDEklGBx1sEPBtaXZlCgV9cIqw=;
 b=AsaVdj3LAjWV2ui8Hxh+K9/2/yv21bhyHV50kfQaQcnjQJtmKjdvAVI979whXYZgxwRi9+elt
 SXzgNtkFqeIDxD9RgI+HDgrsjZ8NCHN09uUHoADlSo2XeIo949/MCag
X-Developer-Key: i=pevans@redhat.com; a=ed25519;
 pk=FiEGOtG+ZP84uBk/jMiZw5VIXkFNf2kYXBz4Uh5pYTo=
X-Endpoint-Received: by B4 Relay for pevans@redhat.com/20261215 with auth_id=1889
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit eaa326f5a8e8 ("scsi: scsi_debug: Enable different command
definitions for different device types") added a device type mask to
each command definition, but scsi_debug_queuecommand() only checks it
while searching the attached definitions of an opcode. An opcode with a
single definition is assumed to match whatever the device type is.

The tape-only commands ERASE(6), WRITE FILEMARKS(6) and SPACE(6) have a
single DS_SSC definition, so their handlers also run on a disk
(ptype=0). There devip->tape_blocks[] is NULL, and resp_erase(),
resp_write_filemarks() and resp_space() dereference it:

  # modprobe scsi_debug dev_size_mb=8
  # sg_raw /dev/sgN 19 00 00 00 00 00

  BUG: kernel NULL pointer dereference, address: 0000000000000000
  #PF: supervisor write access in kernel mode
  #PF: error_code(0x0002) - not-present page
  Oops: Oops: 0002 [#1] SMP NOPTI
  CPU: 4 UID: 0 PID: 2817 Comm: sg_raw Not tainted 7.4.0-0.rc7.53.fc46.x86_64 #1 PREEMPT(lazy)
  RIP: 0010:resp_erase+0x33/0xa0 [scsi_debug]
  Call Trace:
   <TASK>
   schedule_resp.isra.0+0x1d5/0x530 [scsi_debug]
   scsi_debug_queuecommand+0x3da/0xc96 [scsi_debug]
   scsi_dispatch_cmd+0x8a/0x220
   scsi_queue_rq+0x4d5/0x750
   blk_mq_dispatch_rq_list+0x241/0x530
   __blk_mq_sched_dispatch_requests+0xa4/0x180
   blk_mq_sched_dispatch_requests+0x2d/0x70
   blk_mq_run_hw_queue+0x2ab/0x330
   sg_common_write.isra.0+0xe1/0x200
   sg_new_write.isra.0+0x1f0/0x310
   sg_ioctl_common+0x194/0xd00
   sg_ioctl+0x4b/0xc0
   __x64_sys_ioctl+0xb9/0x100
   do_syscall_64+0xc2/0x4a0
   entry_SYSCALL_64_after_hwframe+0x76/0x7e
   </TASK>

WRITE FILEMARKS(6) and SPACE(6) with a count of 1 crash the same way.

Check the mask for single-definition opcodes too, and report INVALID
COMMAND OPERATION CODE, as is already done when no attached definition
matches. Command dispatch then agrees with REPORT SUPPORTED OPERATION
CODES, which already leaves these definitions out. The other
single-definition opcodes limited to some device types are now rejected
on the other types as well: LOG SENSE, READ CAPACITY(10), UNMAP, WRITE
BUFFER and COMPARE AND WRITE on tapes, and REWIND, READ BLOCK LIMITS,
LOCATE(10) and FORMAT MEDIUM on other devices.

Tested on 7.4.0-rc7 with the patched module built out of tree: on a
disk, all three commands now fail with ILLEGAL REQUEST, INVALID COMMAND
OPERATION CODE, and on a ptype=1 tape, mt erase, weof, fsf, eod and
rewind still succeed.

The crash was found while running the mtx and scsitape tools against a
scsi_debug disk. The cause was located and this fix written with the
help of an AI coding assistant (Claude).

Fixes: eaa326f5a8e8 ("scsi: scsi_debug: Enable different command definitions for different device types")
Signed-off-by: Paul Evans <pevans@redhat.com>
---
 drivers/scsi/scsi_debug.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/scsi/scsi_debug.c b/drivers/scsi/scsi_debug.c
index 8fe37cc0be4e..0039988a4a0e 100644
--- a/drivers/scsi/scsi_debug.c
+++ b/drivers/scsi/scsi_debug.c
@@ -9816,7 +9816,11 @@ static enum scsi_qc_status scsi_debug_queuecommand(struct Scsi_Host *shost,
 				mk_sense_invalid_opcode(scp);
 			goto check_cond;
 		}
-	}	/* else (when na==0) we assume the oip is a match */
+	} else if (unlikely((devsel & oip->devsel) == 0)) {
+		/* the only definition of this opcode is for other device types */
+		mk_sense_invalid_opcode(scp);
+		goto check_cond;
+	}
 	flags = oip->flags;
 	if (unlikely(F_INV_OP & flags)) {
 		mk_sense_invalid_opcode(scp);

---
base-commit: e9eeb9739955a406775a13bea042ef1c34a7815c
change-id: 20261215-scsi-debug-devsel-e3c41f13a4c9

Best regards,
-- 
Paul Evans <pevans@redhat.com>

