From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 01:18:38 +0700
Subject: [PATCH v2] usb: chipidea: host: Bounce pre-mapped URBs properly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-chipidea-premapped-urb-v2-1-c7b1aff636d2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WNQQqDMBAAvxL27BYT0Yqn/kM8xM2qW6qGRKVF/
 HvRPqDHgWFmh8hBOEKldgi8SZR5gkqZRAENduoZxUGlwKSm0EaXSIN4cWzRBx6t9+xwDS22BZH
 N0syZjiBR4AN38r7CdfPjuLZPpuWsncYgcZnD5zpv+vT+TjaNGqmjQufZ3aRl/uhHK68bzSM0x
 3F8AUPF6rPOAAAA
X-Change-ID: 20261218-chipidea-premapped-urb-b6cca303d2fc
To: Xu Yang <xu.yang_2@nxp.com>, Peter Chen <peter.chen@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Dmitry Osipenko <digetx@gmail.com>, Thierry Reding <treding@nvidia.com>, 
 Peter Geis <pgwipeout@gmail.com>
Cc: =?utf-8?q?Micha=C5=82_Miros=C5=82aw?= <mirq-linux@rere.qmqm.pl>, 
 linux-usb@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797617918; l=3779;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=WWJSDnbUyIw6p+VXOiNEakzJDVR5uTt3v/BpTRtGEkY=;
 b=tdj2UMKA9leR8MfIuhqnt/JGjWsCogtfj0lsZrH/j+w5G/DCQ3qBXQEs/F0EpseOQSrYICzwz
 rjNunKbhr7LC/mf8O4g8guK0ET4W1Br5bumcLBhSX7B4aYqqajj30AX
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With URB_NO_TRANSFER_DMA_MAP the controller uses urb->transfer_dma, so
replacing urb->transfer_buffer with a bounce buffer changes nothing: the
transfer still goes to the original buffer, and for IN the untouched
bounce buffer is then copied over the received data.

This breaks the SHIELD Portable (Tegra114) gamepad: its 14-byte HID
reports never change.

Check the alignment of transfer_dma for these URBs and drop the flag
while the bounce buffer is in place, so the core maps it. transfer_dma
and the flag are restored afterwards. Pre-mapped URBs without a CPU
address or with an sg table are left alone.

Fixes: fc53d5279094 ("usb: chipidea: tegra: Support host mode")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Tested on the NVIDIA SHIELD Portable (Tegra114, roth) on v7.4-rc7:
the built-in gamepad reports stick and button state again.

I wrote v1. The v2 rework was written by the Claude AI assistant after
the Sashiko review; I reviewed it and tested it on the device.
---
Changes in v2:
- Bounce unaligned pre-mapped URBs instead of skipping all of them
- Fixes tag points at the commit that added the bounce code
- New subject, was "Do not bounce pre-mapped URBs"
- Link to v1: https://patch.msgid.link/20261218-chipidea-premapped-urb-v1-1-cfc615372085@gmail.com
---
 drivers/usb/chipidea/host.c | 22 ++++++++++++++++++++--
 1 file changed, 20 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/chipidea/host.c b/drivers/usb/chipidea/host.c
index 3862aebccb23..8c50c486b0e0 100644
--- a/drivers/usb/chipidea/host.c
+++ b/drivers/usb/chipidea/host.c
@@ -32,6 +32,8 @@ struct ehci_ci_priv {
 
 struct ci_hdrc_dma_aligned_buffer {
 	void *original_buffer;
+	dma_addr_t original_dma;
+	unsigned int original_flags;
 	u8 data[];
 };
 
@@ -397,6 +399,10 @@ static void ci_hdrc_free_dma_aligned_buffer(struct urb *urb, bool copy_back)
 	temp = container_of(urb->transfer_buffer,
 			    struct ci_hdrc_dma_aligned_buffer, data);
 	urb->transfer_buffer = temp->original_buffer;
+	if (temp->original_flags) {
+		urb->transfer_dma = temp->original_dma;
+		urb->transfer_flags |= temp->original_flags;
+	}
 
 	if (copy_back && usb_urb_dir_in(urb)) {
 		size_t length;
@@ -415,11 +421,20 @@ static void ci_hdrc_free_dma_aligned_buffer(struct urb *urb, bool copy_back)
 static int ci_hdrc_alloc_dma_aligned_buffer(struct urb *urb, gfp_t mem_flags)
 {
 	struct ci_hdrc_dma_aligned_buffer *temp;
+	bool aligned;
 
 	if (urb->num_sgs || urb->sg || urb->transfer_buffer_length == 0)
 		return 0;
-	if (IS_ALIGNED((uintptr_t)urb->transfer_buffer, 4)
-	    && IS_ALIGNED(urb->transfer_buffer_length, 4))
+
+	if (urb->transfer_flags & URB_NO_TRANSFER_DMA_MAP) {
+		if (!urb->transfer_buffer || urb->sgt)
+			return 0;
+		aligned = IS_ALIGNED(urb->transfer_dma, 4);
+	} else {
+		aligned = IS_ALIGNED((uintptr_t)urb->transfer_buffer, 4);
+	}
+
+	if (aligned && IS_ALIGNED(urb->transfer_buffer_length, 4))
 		return 0;
 
 	temp = kmalloc(sizeof(*temp) + ALIGN(urb->transfer_buffer_length, 4), mem_flags);
@@ -431,7 +446,10 @@ static int ci_hdrc_alloc_dma_aligned_buffer(struct urb *urb, gfp_t mem_flags)
 		       urb->transfer_buffer_length);
 
 	temp->original_buffer = urb->transfer_buffer;
+	temp->original_dma = urb->transfer_dma;
+	temp->original_flags = urb->transfer_flags & URB_NO_TRANSFER_DMA_MAP;
 	urb->transfer_buffer = temp->data;
+	urb->transfer_flags &= ~URB_NO_TRANSFER_DMA_MAP;
 	urb->transfer_flags |= URB_ALIGNED_TEMP_BUFFER;
 
 	return 0;

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-chipidea-premapped-urb-b6cca303d2fc

Best regards,
--  
Azkali Manad <azkali.limited@gmail.com>

