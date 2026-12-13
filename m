From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 13 Dec 2026 08:48:56 -0500
Subject: [PATCH wireless 5/6] wifi: mt76: usb: do not hand up more than
 what was received
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-disp-dc649372-v1-5-3dd14fffb92b@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797169731; l=2065;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=NYcHF42VNuGsblFfJPnaD/PUQOkDnbOdN+t6Y79jXBg=;
 b=j2Z2bK1oo3SvwDpb50co26wRgODkDmzQPjaJUjmH+xx67/VsCUbZ2m6D9XAHQSW8fLK9NLO/P
 R9fzQZ5DoruBMlFEy8Vyqtb7fhmf780HxaqgpkgFgZBzH73QhqBEntx
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For drivers with MT_DRV_RX_DMA_HDR, mt76u_get_rx_entry_len() returns the
length in the frame's header without checking it against the length of
the transfer. With scatter-gather the frame is built from the header's
length, so if a transfer is shorter than its header says, the frame is
handed up with whatever the RX buffers held before, which for a new
page of the pool is uninitialized memory.

Limit the length to what was received. Without scatter-gather the frame
was already limited that way.

Fixes: 94d4d07675fa ("mt76: mt76u: introduce MT_DRV_RX_DMA_HDR flag")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter, with the model sending one event
whose header says more than the transfer holds.

With scatter-gather, header 6000 and transfer 600: before, a frame of
6000 bytes is handed up; after, 600 bytes. Without scatter-gather,
header 3000 and transfer 600: 600 bytes before and after. Transfers
that are padded past their header length are handed up the same before
and after.

I do not know of an adapter that sends such a transfer. In the MT7961
firmware I found no event path that mt7921 can trigger and that sends
less over USB than its header says. The data path is in hardware, so I
cannot tell whether it does. No real adapter was measured for this
patch.
---
 drivers/net/wireless/mediatek/mt76/usb.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 007e804c8292..95b7ce493f2a 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -477,7 +477,7 @@ mt76u_get_rx_entry_len(struct mt76_dev *dev, u8 *data,
 
 	dma_len = get_unaligned_le16(data);
 	if (dev->drv->drv_flags & MT_DRV_RX_DMA_HDR)
-		return dma_len;
+		return min_t(u32, dma_len, data_len);
 
 	min_len = MT_DMA_HDR_LEN + MT_RX_RXWI_LEN + MT_FCE_INFO_LEN;
 	if (data_len < min_len || !dma_len ||

-- 
2.56.1

