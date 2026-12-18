From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 19:56:00 +0700
Subject: [PATCH] usb: chipidea: host: Do not bounce pre-mapped URBs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-chipidea-premapped-urb-v1-1-cfc615372085@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQqDMAwA0F8JORuwFUT6K2OHNo0zg7mQzjEQ/
 122Hd/l7djEVRom2NHlrU2fKyYIHSAveb0JacUEGPs4hhgm4kVNq2Qyl0c2k0qbFyojcx76oca
 ZsQM0l1k/v/hy/btt5S78+m54HCfGBn3yegAAAA==
X-Change-ID: 20261218-chipidea-premapped-urb-b6cca303d2fc
To: Xu Yang <xu.yang_2@nxp.com>, Peter Chen <peter.chen@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 =?utf-8?q?Micha=C5=82_Miros=C5=82aw?= <mirq-linux@rere.qmqm.pl>
Cc: linux-usb@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797598559; l=1545;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=zRWxn6Bbjy7fNuSn0TRtfA1XF+ONbiWdeHe2PApifUg=;
 b=VRG4tE6wcoV3HidnUk67qMtqJTjQfBgcynyJwSZGE2rPJDbDD6NXWDGAZQAVOVkeO2u7G8z6O
 gdz/Og4tDRvBsmZzmmTv1RrrURRMcqE7XvKz2VrT1KgsPy33nlCG1oB
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With URB_NO_TRANSFER_DMA_MAP the controller writes to urb->transfer_dma,
not to the bounce buffer, which is then copied over the received data.

This breaks the SHIELD Portable (Tegra114) gamepad: its 14-byte HID
reports never change.

Pre-mapped buffers are aligned and at least 32 bytes long, so skip them.

Fixes: 7ab8716713c9 ("usb: chipidea: Fix DMA overwrite for Tegra")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Tested on the NVIDIA SHIELD Portable (Tegra114, roth) on v7.4-rc7:
the built-in gamepad reports stick and button state again.
---
 drivers/usb/chipidea/host.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/chipidea/host.c b/drivers/usb/chipidea/host.c
index 3862aebccb23..597ea1283a05 100644
--- a/drivers/usb/chipidea/host.c
+++ b/drivers/usb/chipidea/host.c
@@ -416,7 +416,8 @@ static int ci_hdrc_alloc_dma_aligned_buffer(struct urb *urb, gfp_t mem_flags)
 {
 	struct ci_hdrc_dma_aligned_buffer *temp;
 
-	if (urb->num_sgs || urb->sg || urb->transfer_buffer_length == 0)
+	if (urb->num_sgs || urb->sg || urb->transfer_buffer_length == 0
+	    || (urb->transfer_flags & URB_NO_TRANSFER_DMA_MAP))
 		return 0;
 	if (IS_ALIGNED((uintptr_t)urb->transfer_buffer, 4)
 	    && IS_ALIGNED(urb->transfer_buffer_length, 4))

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-chipidea-premapped-urb-b6cca303d2fc

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

