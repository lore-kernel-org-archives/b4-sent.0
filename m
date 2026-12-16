From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 16 Dec 2026 10:29:31 +0800
Subject: [PATCH rtw-next] wifi: rtl8xxxu: validate RX packet size in
 rtl8xxxu_parse_rxdesc16()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-rtl8xxxu-rxdesc16-size-v1-1-94bad6768047@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIr3IWsC/3WNSw7CMBBDr1LNmpGaACniKqiLfAYahAKaSSGi6
 t1JYM3S9rO9gBBHEjh2CzA9o8R7qkJtOvCTTRfCGKoG3WujtDLI+XYopczIJZD46kh8Ew6BtmY
 3kNnbHmr5wXSO5Tt8As4vTFQyjL9EZncln9tuY50VQsc2+alZfx4aBev6AQJLFhGyAAAA
X-Change-ID: 20261216-rtl8xxxu-rxdesc16-size-7de3647e65a0
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, 
 Jes Sorensen <Jes.Sorensen@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797388170; l=1561;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=OW6z3jeBTHYB+uNoUyg1gllETQs3G+4NqF5+1+KTuYU=;
 b=3wdrOrUHQZZCrPpM0QlNRRjhSGkEw7CyiGpMY5f1U+FXgJe28pivwjyJLcsiIiLGfbggiqQv1
 a0mXHHEaER2BhcRfDCTcytmavV3i/yodNqmv3AiipGhgjXeuAHRf0e6
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtl8xxxu_parse_rxdesc16() does not check that the USB transfer holds
each packet, or that the driver info holds the PHY status. A short
transfer or a bad descriptor then makes it read up to 28 bytes past the
data the device sent.

Drop such a packet.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
This adds one check per received frame. Would that be fine here?

I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/realtek/rtl8xxxu/core.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/realtek/rtl8xxxu/core.c b/drivers/net/wireless/realtek/rtl8xxxu/core.c
index b332d28119de..4a1d7a1a1ec1 100644
--- a/drivers/net/wireless/realtek/rtl8xxxu/core.c
+++ b/drivers/net/wireless/realtek/rtl8xxxu/core.c
@@ -6571,6 +6571,10 @@ int rtl8xxxu_parse_rxdesc16(struct rtl8xxxu_priv *priv, struct sk_buff *skb)
 		if (rx_desc->rpt_sel) {
 			skb_queue_tail(&priv->c2hcmd_queue, skb);
 			schedule_work(&priv->c2hcmd_work);
+		} else if (unlikely(skb->len < drvinfo_sz + desc_shift + pkt_len ||
+				    (rx_desc->phy_stats &&
+				     drvinfo_sz < sizeof(*phy_stats)))) {
+			kfree_skb(skb);
 		} else {
 			struct ieee80211_hdr *hdr;
 

---
base-commit: b866fd20c9077c979a6269594f9cf7f77df09119
change-id: 20261216-rtl8xxxu-rxdesc16-size-7de3647e65a0

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

