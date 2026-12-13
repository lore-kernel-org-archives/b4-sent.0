From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:48:52 -0500
Subject: [PATCH wireless 1/6] wifi: mt76: usb: do not mark the end of an
 empty RX sg list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-dc649372-v1-1-3dd14fffb92b@proton.me>
References: <20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me>
In-Reply-To: <20261213-b4-disp-dc649372-v1-0-3dd14fffb92b@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Peter Chiu <chui-hao.chiu@mediatek.com>, 
 YuanZhe Liu <25031212351@stu.xidian.edu.cn>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-kernel@vger.kernel.org, 
 linux-wireless@vger.kernel.org, Shayne Chen <shayne.chen@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169731; l=2251;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=eCawb6S1lp5l1kAjqVSSgxHbe2V1IC6kHbQt1PZ0BQI=;
 b=kkoxa12SQLEoIk0tbBkCTNVQE4k6mnLGWSyPGP330nmsuYP/AwJkRY4o0pMl6ZMA1CcrOxJjx
 y38oyyNnFa2DpF4za6B8RDoZhkeDrD0NbjCydWy9fi7TE6FlpKMIyH5
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76u_fill_rx_sg() ends by marking the last entry of the sg list. When
the first allocation fails, the list is empty: sg_init_marker() is
called with a count of 0 and, since the count is unsigned, marks entry
UINT_MAX. On 64-bit that is a write far outside the URB. On 32-bit the
index wraps to the entry before the list, which is the end of the same
struct urb. It happens when the RX URBs are allocated at probe and when
a URB of the main RX queue is refilled.

Skip the marker when the list is empty. The function still returns
-ENOMEM, and probe then fails with that error.

Fixes: b40b15e1521f ("mt76: add usb support to mt76 layer")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. With scatter-gather on and one page
allocation of the first fill made to fail (fail_page_alloc with a stack
filter on mt76u_alloc_queues(), then again with a test hook):

  before: probe ends in a page fault with the instruction pointer in
          mt76u_refill_rx() (mt76u_fill_rx_sg() is inlined there).
          With the hook the fault address was checked: it is the KASAN
          shadow of urb->sg + 0xffffffff * 32
  after:  probe fails with -ENOMEM and prints nothing else

Before the patch, the same fault happens at run time, when the first
buffer of a refill cannot be allocated. Without scatter-gather, the
function is not used and probe fails with -ENOMEM before and after.

The 32-bit case is from reading the code; nothing 32-bit was run.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index f6464315e374..5da342d21a42 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -361,7 +361,8 @@ mt76u_fill_rx_sg(struct mt76_dev *dev, struct mt76_queue *q, struct urb *urb,
 
 	urb->num_sgs = max_t(int, i, urb->num_sgs);
 	urb->transfer_buffer_length = urb->num_sgs * q->buf_size;
-	sg_init_marker(urb->sg, urb->num_sgs);
+	if (urb->num_sgs)
+		sg_init_marker(urb->sg, urb->num_sgs);
 
 	return i ? : -ENOMEM;
 }

-- 
2.56.1

