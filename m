From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:48:57 -0500
Subject: [PATCH wireless 6/6] wifi: mt76: usb: do not limit the RX buffers
 to ZONE_DMA32
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-dc649372-v1-6-3dd14fffb92b@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169731; l=4802;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=gAAuQOuk9oUJu4xQHNiFix/LkwmeR1EtMxMvqNeZivg=;
 b=LBe9et4XbtlKXmI6vyZucIqbvfpOQu0bk5fxe0RSld/58vaezfy19EH1GoXcPCftMvE6qbXE+
 6EAbCHu7PBvCV9WL9V5L5ZQ7uoRp4FU9LubqwJZO3Eqm7J+Gmfc2ylJ
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit a9730354ca26 ("wifi: mt76: use GFP_DMA32 for page_pool
buffer allocation"), mt76_get_page_pool_buf() asks for GFP_DMA32 for
every caller, USB included. The flag was added for WED offloading,
which is mmio only. The USB page pools do no DMA mapping: the USB core
maps the buffers for the host controller, through the IOMMU, or through
swiotlb when the controller cannot reach them, as it does for the TX
skbs. With the flag the RX buffers can only come from ZONE_DMA32 and
ZONE_DMA, so on a machine with memory above 4 GiB the atomic allocation
fails when those two are low, however much is free in the other zones.

Allocate the USB RX buffers with page_pool_dev_alloc_frag(), as before
that commit. mt76_get_page_pool_buf() and its other callers are not
changed.

Fixes: a9730354ca26 ("wifi: mt76: use GFP_DMA32 for page_pool buffer allocation")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, on a VM with memory above 4 GiB.

Where the buffers are, with scatter-gather: with 1/6 and 2/6 alone, all
640 buffers of the two RX queues are in ZONE_DMA32; with the series,
all in ZONE_NORMAL.

With ZONE_DMA32 and ZONE_DMA used up by a test module, and ZONE_NORMAL
left alone:

  probe, with scatter-gather:
    with 1/6 and 2/6 alone:  -ENOMEM
    with the series:         it works
  1000 frames whose pages a test hook keeps (as full socket queues
  would), while the zones are held, without scatter-gather:
    without the series:      all 128 buffers of the main RX queue are
                             lost, the MCU command times out, and
                             after the chip reset KASAN reports a
                             null-ptr-deref in dummy_timer(), where
                             the host controller copies into the
                             URB's buffer
    with 1/6 and 2/6 alone:  935 are dropped and no URB is lost
    with the series:         none is dropped

The cost falls on a host controller that cannot reach a page
above 4 GiB. With an IOMMU the USB core maps the buffer; with swiotlb
the buffer is bounced, which copies it twice for each transfer on such
a controller. With neither (on x86: iommu=off, memory above 4 GiB and
a 32-bit controller), usb_hcd_map_urb_for_dma() fails and the submit
is refused with -EAGAIN: probe fails at the first RX submit, or RX
stops later at the first buffer from above 4 GiB. This was also true
before a9730354ca26, and it is true for the TX skbs today. dummy_hcd
maps nothing, so this side was read, not run.

This patch does not apply without 2/6.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 25 +++++++++++++++++++------
 1 file changed, 19 insertions(+), 6 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 95b7ce493f2a..32c75ce830e3 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -333,6 +333,18 @@ mt76u_set_endpoints(struct usb_interface *intf,
 	return 0;
 }
 
+/* The USB core maps the buffers for the host controller: no zone limit */
+static void *mt76u_rx_get_buf(struct mt76_queue *q, u32 *offset)
+{
+	struct page *page;
+
+	page = page_pool_dev_alloc_frag(q->page_pool, offset, q->buf_size);
+	if (!page)
+		return NULL;
+
+	return page_address(page) + *offset;
+}
+
 static int
 mt76u_fill_rx_sg(struct mt76_dev *dev, struct mt76_queue *q, struct urb *urb,
 		 int nsgs)
@@ -341,9 +353,9 @@ mt76u_fill_rx_sg(struct mt76_dev *dev, struct mt76_queue *q, struct urb *urb,
 
 	for (i = 0; i < nsgs; i++) {
 		void *data;
-		int offset;
+		u32 offset;
 
-		data = mt76_get_page_pool_buf(q, &offset, q->buf_size);
+		data = mt76u_rx_get_buf(q, &offset);
 		if (!data)
 			break;
 
@@ -372,13 +384,13 @@ mt76u_refill_rx(struct mt76_dev *dev, struct mt76_queue *q,
 		struct urb *urb, int nsgs)
 {
 	enum mt76_rxq_id qid = q - &dev->q_rx[MT_RXQ_MAIN];
-	int offset;
+	u32 offset;
 
 	if (qid == MT_RXQ_MAIN && dev->usb.sg_en)
 		return mt76u_fill_rx_sg(dev, q, urb, nsgs);
 
 	urb->transfer_buffer_length = q->buf_size;
-	urb->transfer_buffer = mt76_get_page_pool_buf(q, &offset, q->buf_size);
+	urb->transfer_buffer = mt76u_rx_get_buf(q, &offset);
 
 	return urb->transfer_buffer ? 0 : -ENOMEM;
 }
@@ -530,10 +542,11 @@ mt76u_build_rx_skb(struct mt76_dev *dev, void *data,
 static int
 mt76u_rx_get_bufs(struct mt76_queue *q, void **bufs, int nbufs)
 {
-	int i, offset;
+	u32 offset;
+	int i;
 
 	for (i = 0; i < nbufs; i++) {
-		bufs[i] = mt76_get_page_pool_buf(q, &offset, q->buf_size);
+		bufs[i] = mt76u_rx_get_buf(q, &offset);
 		if (!bufs[i])
 			goto error;
 	}

-- 
2.56.1

