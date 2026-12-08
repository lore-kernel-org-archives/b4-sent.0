From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 08 Dec 2026 15:51:42 +0800
Subject: [PATCH rtw-next] wifi: rtw88: sdio: reject RX requests larger than
 the RX FIFO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rtw88-sdio-rx-len-v1-1-dcaca0b3067a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAA23F2sC/22MwQ6CMBBEf4Xs2U2gBUF/xXhoyyprTDG7VZsQ/
 t2iV48z8+YtoCRMCsdqAaEXK8+xhGZXQZhcvBLyWDKY2uwbU/co6T0MqCPPKBnvFNHbPriutZ0
 9tFB+D6EL56/zBAXHSDnB+bfo098opE25sd4poRcXw7RVf+QFgHX9ALRGUnWoAAAA
X-Change-ID: 20261207-rtw88-sdio-rx-len-b37ca5435394
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796716301; l=1962;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=v3uAAXe68Jctjc8LT1JeMZgNcaA+Bj26UURtQ+3DYaE=;
 b=CdxLS8LLl3TZzItGhGulS0zgwyRSdmnpcVGHQQ3WIEPGsdjSY7Dbidf+KAgp5wgnIw3y5HJ05
 q4Sv+cmFWL1DcyAS4rffcz2Xb9thZMyKb9ImkmWATjf3UkIpjkYS0aL
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A failed 32-bit read of REG_SDIO_RX0_REQ_LEN returns 0xffffffff. This
length wraps to 0 when aligned. The RX path then parses stale bytes of
an empty skb as RX descriptors and can read up to about 11 KB past it.

On a card without multi-block support, a reported length such as
0xffffffc0 wraps in the skb allocation instead. The read from the card
then writes past the small skb.

Reject a request larger than the RX FIFO. A valid request should fit
in the FIFO.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 65371a3f14e7 ("wifi: rtw88: sdio: Add HCI implementation for SDIO based chipsets")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
This adds one check per RX request, not per packet. Would that be fine
here?

I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/realtek/rtw88/sdio.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/net/wireless/realtek/rtw88/sdio.c b/drivers/net/wireless/realtek/rtw88/sdio.c
index 82d7de41b172..a25780f7a510 100644
--- a/drivers/net/wireless/realtek/rtw88/sdio.c
+++ b/drivers/net/wireless/realtek/rtw88/sdio.c
@@ -1416,6 +1416,13 @@ static int rtw_sdio_rxfifo_recv(struct rtw_dev *rtwdev, u32 rx_len)
 	u8 *rx_desc;
 	int ret;
 
+	if (unlikely(rx_len > chip->rxff_size)) {
+		rtw_dbg(rtwdev, RTW_DBG_SDIO,
+			"oversized RX request: %u, RX FIFO size %u\n",
+			rx_len, chip->rxff_size);
+		return -EINVAL;
+	}
+
 	bufsz = sdio_align_size(rtwsdio->sdio_func, rx_len);
 
 	skb = dev_alloc_skb(bufsz);

---
base-commit: 38484734f73b27cf991170262ca447c6feed27fd
change-id: 20261207-rtw88-sdio-rx-len-b37ca5435394

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

