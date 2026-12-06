From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 18:15:43 +0800
Subject: [PATCH rtw-next] wifi: rtlwifi: pci: reject oversized RX packets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rtlwifi-pci-rx-len-v1-1-b42986e5ba4f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAM41FWsC/22MwQrCMBBEf6Xs2YUm0qL+inhI1q1dKbFsUhso/
 XcTvXqcmTdvg8gqHOHSbKD8liivUII5NECjCw9GuZcMtrW9sW2PmqZVBsGZBDXjxAHPRyL2xnU
 n7qAcZ+VB8ld6BU0rBs4Jbr8lLv7JlKqzst5FRq8u0FirP/ZKwL5/AFOofIGqAAAA
X-Change-ID: 20261206-rtlwifi-pci-rx-len-93cceb1a58e5
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, 
 Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796552142; l=2464;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=6+P3a+tQVTot2qBq29AG63O7+IQ10lZdMGk9W0b7Yjs=;
 b=ZlkPospIbEeIwbjJk1XiEINXylalur5340DW1ynndwYku4+ZJguSZ+eaGkuTYA4d0v1AUFvXC
 OEyfo/sWTf4ANeHmJl26giMZAlF0Ex0bDnWnRyEX7cGFIs3g1TLDjFG
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RX path checks the packet length against the skb tailroom, not
against the smaller DMA buffer. A corrupted descriptor then hands
mac80211 up to about 7 KB that the device did not write.

Drop the packet when it does not fit in the DMA buffer.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 0c8173385e54 ("rtl8192ce: Add new driver")
Cc: stable@vger.kernel.org
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/realtek/rtlwifi/pci.c | 18 +++++++++---------
 1 file changed, 9 insertions(+), 9 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtlwifi/pci.c b/drivers/net/wireless/realtek/rtlwifi/pci.c
index d3b79d0d3eb6..4c29d9596c15 100644
--- a/drivers/net/wireless/realtek/rtlwifi/pci.c
+++ b/drivers/net/wireless/realtek/rtlwifi/pci.c
@@ -681,6 +681,7 @@ static void _rtl_pci_rx_interrupt(struct ieee80211_hw *hw)
 	/*RX NORMAL PKT */
 	while (count--) {
 		struct ieee80211_hdr *hdr;
+		u32 reserve;
 		__le16 fc;
 		u16 len;
 		/*rx buffer descriptor */
@@ -736,18 +737,17 @@ static void _rtl_pci_rx_interrupt(struct ieee80211_hw *hw)
 		len = rtlpriv->cfg->ops->get_desc(hw, (u8 *)pdesc, false,
 						  HW_DESC_RXPKT_LEN);
 
-		if (skb->end - skb->tail > len) {
+		reserve = stats.rx_drvinfo_size + stats.rx_bufshift;
+		if (rtlpriv->use_new_trx_flow)
+			reserve += 24;
+
+		if (likely(reserve + len <= rtlpci->rxbuffersize)) {
 			skb_put(skb, len);
-			if (rtlpriv->use_new_trx_flow)
-				skb_reserve(skb, stats.rx_drvinfo_size +
-					    stats.rx_bufshift + 24);
-			else
-				skb_reserve(skb, stats.rx_drvinfo_size +
-					    stats.rx_bufshift);
+			skb_reserve(skb, reserve);
 		} else {
 			rtl_dbg(rtlpriv, COMP_ERR, DBG_WARNING,
-				"skb->end - skb->tail = %d, len is %d\n",
-				skb->end - skb->tail, len);
+				"oversized RX packet: %u, buffer size %u\n",
+				reserve + len, rtlpci->rxbuffersize);
 			dev_kfree_skb_any(skb);
 			goto new_trx_end;
 		}

---
base-commit: 38484734f73b27cf991170262ca447c6feed27fd
change-id: 20261206-rtlwifi-pci-rx-len-93cceb1a58e5

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

