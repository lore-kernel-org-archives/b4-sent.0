From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:48:53 -0500
Subject: [PATCH wireless 2/6] wifi: mt76: usb: do not lose an RX URB when
 no buffer can be allocated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-dc649372-v1-2-3dd14fffb92b@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169731; l=7025;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=G6SGZSENO7hOezSHmRM/94iHc3IB1YWf+G04jOBEOto=;
 b=Qps8i5zpm1Q5xWOPPzu0b7TEh6Ds6v5DoXGz16dCftDASYpCYwMdWHC+1Rl9euT6WEmx7/UPQ
 L+3DV5X6VpJBBZ2kT7vLZK37Blba/zr2whHSQn3Bw/4WcAgRgs8XGHh
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt76u_process_rx_queue() gives the buffers of a completed URB to the
skb and only then allocates new ones. That allocation is atomic and can
fail. The loop then ends with the URB off the queue and not submitted
again, so its slot never completes: the next completion that reaches
the slot triggers the "rx urb mismatch" warning, and that URB and every
later one are dropped without being submitted again. RX is dead from
then on. When the URBs are submitted again, by the chip reset that
mt7921u and mt7925u run after an MCU timeout or by a resume, the URB
without a buffer goes out too: the host controller gets a NULL transfer
buffer, or with scatter-gather the driver reads the frame through NULL.

Allocate the new buffers before the skb is built. With no memory, drop
the frame and submit the URB again with the buffers it has.

Fixes: b40b15e1521f ("mt76: add usb support to mt76 layer")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, with kasan.fault=panic and a hook
that makes one buffer allocation fail.

Before, without scatter-gather: one entry is left without a buffer and
127 URBs are in flight. After 127 more completions, "rx urb mismatch"
is printed once and nothing is delivered any more. The next MCU command
times out (the model sends its MCU responses on the data endpoint,
which is what mt792xu_dma_rx_evt_ep4() asks the chip for), the chip
reset submits the URBs again, and KASAN reports a null-ptr-deref write
in dummy_timer(), where the host controller copies into the URB's
buffer.
Before, with scatter-gather and 1/6: the same up to the reset, and then
a general protection fault (KASAN: null-ptr-deref) in
mt76u_process_rx_queue().

After: the frame is dropped and no URB is lost. In every case run (no
scatter-gather, scatter-gather, a burst of 300 frames, the second
buffer of a two-buffer frame, a failed skb allocation), the frames
delivered are the frames sent minus the dropped ones, 128 URBs are in
flight at every reading, there is no "rx urb mismatch", and no page of
the pool is outstanding after an unbind. Where an MCU command was sent
(the first three cases), it gets its response.

Two things change besides the fix. The old partial refill left a URB
with a shorter sg list for good; now the list keeps its size, and the
part of mt76u_fill_rx_sg() that put the cut-off buffers back is no
longer reached. And the dropped frame can be the response to an MCU
command, on either RX queue. Measured with the whole series and the
dropped response on the MCU queue: that command fails with -ETIMEDOUT
after 3 s, the driver resets the chip, and 128 URBs are in flight on
both queues again within another 2 s; a second "ip link set up" works
and frames are delivered.

A dropped frame is not counted or logged; the mmio path does the same
when napi_build_skb() fails.

A URB that usb_submit_urb() refuses still leaves the queue; that is
not changed here.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 92 ++++++++++++++++++++++++--------
 1 file changed, 69 insertions(+), 23 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 5da342d21a42..670f525be5f2 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -526,48 +526,100 @@ mt76u_build_rx_skb(struct mt76_dev *dev, void *data,
 	return skb;
 }
 
+/* Get the buffers that replace the ones a frame is about to take */
 static int
-mt76u_process_rx_entry(struct mt76_dev *dev, struct urb *urb,
-		       int buf_size)
+mt76u_rx_get_bufs(struct mt76_queue *q, void **bufs, int nbufs)
+{
+	int i, offset;
+
+	for (i = 0; i < nbufs; i++) {
+		bufs[i] = mt76_get_page_pool_buf(q, &offset, q->buf_size);
+		if (!bufs[i])
+			goto error;
+	}
+
+	return 0;
+
+error:
+	while (i--)
+		mt76_put_page_pool_buf(bufs[i], false);
+
+	return -ENOMEM;
+}
+
+static void
+mt76u_rx_set_bufs(struct mt76_queue *q, struct urb *urb, void **bufs,
+		  int nbufs)
+{
+	int i;
+
+	if (!urb->num_sgs) {
+		urb->transfer_buffer = bufs[0];
+		return;
+	}
+
+	for (i = 0; i < nbufs; i++) {
+		struct page *page = virt_to_head_page(bufs[i]);
+
+		sg_set_page(&urb->sg[i], page, q->buf_size,
+			    bufs[i] - page_address(page));
+	}
+}
+
+static void
+mt76u_process_rx_entry(struct mt76_dev *dev, struct mt76_queue *q,
+		       struct urb *urb)
 {
 	u8 *data = urb->num_sgs ? sg_virt(&urb->sg[0]) : urb->transfer_buffer;
 	int data_len = urb->num_sgs ? urb->sg[0].length : urb->actual_length;
 	int len, nsgs = 1, head_room, drv_flags = dev->drv->drv_flags;
+	void *bufs[MT_RX_SG_MAX_SIZE];
+	int i, rem;
 	struct sk_buff *skb;
 
 	if (!test_bit(MT76_STATE_INITIALIZED, &dev->phy.state))
-		return 0;
+		return;
 
 	len = mt76u_get_rx_entry_len(dev, data, urb->actual_length);
 	if (len < 0)
-		return 0;
+		return;
 
 	head_room = drv_flags & MT_DRV_RX_DMA_HDR ? 0 : MT_DMA_HDR_LEN;
 	data_len = min_t(int, len, data_len - head_room);
 
 	if (len == data_len &&
 	    dev->drv->rx_check && !dev->drv->rx_check(dev, data, data_len))
-		return 0;
+		return;
 
-	skb = mt76u_build_rx_skb(dev, data, data_len, buf_size);
-	if (!skb)
-		return 0;
+	/* The skb takes the buffers that hold the frame. Get the new ones
+	 * first: with no memory, drop the frame and keep the URB's buffers.
+	 */
+	for (rem = len - data_len; rem > 0 && nsgs < urb->num_sgs; nsgs++)
+		rem -= min_t(int, rem, urb->sg[nsgs].length);
+
+	if (mt76u_rx_get_bufs(q, bufs, nsgs))
+		return;
+
+	skb = mt76u_build_rx_skb(dev, data, data_len, q->buf_size);
+	if (!skb) {
+		for (i = 0; i < nsgs; i++)
+			mt76_put_page_pool_buf(bufs[i], false);
+		return;
+	}
 
 	len -= data_len;
-	while (len > 0 && nsgs < urb->num_sgs) {
-		data_len = min_t(int, len, urb->sg[nsgs].length);
+	for (i = 1; i < nsgs; i++) {
+		data_len = min_t(int, len, urb->sg[i].length);
 		skb_add_rx_frag(skb, skb_shinfo(skb)->nr_frags,
-				sg_page(&urb->sg[nsgs]),
-				urb->sg[nsgs].offset, data_len,
-				buf_size);
+				sg_page(&urb->sg[i]), urb->sg[i].offset,
+				data_len, q->buf_size);
 		len -= data_len;
-		nsgs++;
 	}
 
+	mt76u_rx_set_bufs(q, urb, bufs, nsgs);
+
 	skb_mark_for_recycle(skb);
 	dev->drv->rx_skb(dev, MT_RXQ_MAIN, skb, NULL);
-
-	return nsgs;
 }
 
 static void mt76u_complete_rx(struct urb *urb)
@@ -625,19 +677,13 @@ mt76u_process_rx_queue(struct mt76_dev *dev, struct mt76_queue *q)
 {
 	int qid = q - &dev->q_rx[MT_RXQ_MAIN];
 	struct urb *urb;
-	int err, count;
 
 	while (true) {
 		urb = mt76u_get_next_rx_entry(q);
 		if (!urb)
 			break;
 
-		count = mt76u_process_rx_entry(dev, urb, q->buf_size);
-		if (count > 0) {
-			err = mt76u_refill_rx(dev, q, urb, count);
-			if (err < 0)
-				break;
-		}
+		mt76u_process_rx_entry(dev, q, urb);
 		mt76u_submit_rx_buf(dev, qid, urb);
 	}
 }

-- 
2.56.1

