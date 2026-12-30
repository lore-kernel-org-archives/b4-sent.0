From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 02:29:18 -0600
Subject: [PATCH] usb-storage: sddr55: drop the card geometry together with
 the map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-v019-v1-1-c701a80b45e7@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAN3ANGsC/yXMTQqAIBBA4avErBNU+rOrRAvNqaagQjOC6O5ZL
 T94vAs8OkIPdXKBw4M8rUuESBPoRr0MyMhGg+SyEFIqNpswsIMLxWyltOaVzcvMQOw3hz2d36t
 pf/tgJuz2dwD3/QAxvJkTbQAAAA==
X-Change-ID: 20261229-kbug-v019-d89aa08d574b
To: Alan Stern <stern@rowland.harvard.edu>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, usb-storage@lists.one-eyed-alien.net, 
 stable@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619357; l=3360;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=7vI+xP8++zmqfynUZTztBAT4zAjGXtyZbFZpV02PbBY=;
 b=pLtzEHIfe/bTC62Zb0zU8B9NmBtSE5HgV+8slIx+FVkumaxSmUN2bTEyDCfnmvkrJfNBNXViZ
 mmP+J1QHAPkCiInUJp9obDi8LGqhLSpfLzGW3F9RoZ1O4+zSSeBc87e
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

READ_CAPACITY ignores a failure of sddr55_read_map(), and
sddr55_status() frees the map on card removal but keeps max_log_blks.
READ_10 and WRITE_10 then index a NULL map, or one sized for a smaller
card, up to max_log_blks.

Free the map together with the geometry, and fail READ_CAPACITY when
the map cannot be read.

Found by a formal verification tool (CN) and AI-assisted code review.

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Drafted with AI assistance (Claude Code), reviewed by the submitter.

Alan pointed out the unchecked sddr55_read_map() in 2019:
https://lore.kernel.org/all/Pine.LNX.4.44L0.1907290939250.22244-100000@netrider.rowland.org/

Tested under KASAN in QEMU with an emulated SDDR-55. When the map read
fails after a card change, READ_10 and WRITE_10 cause a slab-out-of-bounds
access or a NULL dereference without the patch, and are rejected with it.
---
 drivers/usb/storage/sddr55.c | 25 +++++++++++++++++++------
 1 file changed, 19 insertions(+), 6 deletions(-)

diff --git a/drivers/usb/storage/sddr55.c b/drivers/usb/storage/sddr55.c
index e05e824cd4d1..47c9dc98419e 100644
--- a/drivers/usb/storage/sddr55.c
+++ b/drivers/usb/storage/sddr55.c
@@ -119,6 +119,17 @@ sddr55_bulk_transport(struct us_data *us, int direction,
 	return usb_stor_bulk_transfer_buf(us, pipe, data, len, NULL);
 }
 
+static void sddr55_free_map(struct sddr55_card_info *info)
+{
+	kfree(info->lba_to_pba);
+	kfree(info->pba_to_lba);
+	info->lba_to_pba = NULL;
+	info->pba_to_lba = NULL;
+	info->capacity = 0;
+	info->max_log_blks = 0;
+	info->force_read_only = 0;
+}
+
 /*
  * check if card inserted, if there is, update read_only status
  * return non zero if no card
@@ -151,13 +162,9 @@ static int sddr55_status(struct us_data *us)
 	/* expect to get short transfer if no card fitted */
 	if (result == USB_STOR_XFER_SHORT || result == USB_STOR_XFER_STALLED) {
 		/* had a short transfer, no card inserted, free map memory */
-		kfree(info->lba_to_pba);
-		kfree(info->pba_to_lba);
-		info->lba_to_pba = NULL;
-		info->pba_to_lba = NULL;
+		sddr55_free_map(info);
 
 		info->fatal_error = 0;
-		info->force_read_only = 0;
 
 		set_sense_info (2, 0x3a, 0);	/* not ready, medium not present */
 		return USB_STOR_TRANSPORT_FAILED;
@@ -637,6 +644,7 @@ static unsigned long sddr55_get_capacity(struct us_data *us) {
 		return 0x08000000;
 
 	default: // unknown
+		sddr55_free_map(info);
 		return 0;
 
 	}
@@ -871,6 +879,7 @@ static int sddr55_transport(struct scsi_cmnd *srb, struct us_data *us)
 			return USB_STOR_TRANSPORT_FAILED;
 		}
 
+		sddr55_free_map(info);
 		info->capacity = capacity;
 
 		/*
@@ -892,7 +901,11 @@ static int sddr55_transport(struct scsi_cmnd *srb, struct us_data *us)
 		((__be32 *) ptr)[1] = cpu_to_be32(PAGESIZE);
 		usb_stor_set_xfer_buf(ptr, 8, srb);
 
-		sddr55_read_map(us);
+		if (sddr55_read_map(us)) {
+			sddr55_free_map(info);
+			set_sense_info(3, 0x11, 0);	/* unrecovered read error */
+			return USB_STOR_TRANSPORT_FAILED;
+		}
 
 		return USB_STOR_TRANSPORT_GOOD;
 	}

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261229-kbug-v019-d89aa08d574b

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

