From: Veltos-Core <veltoscore@proton.me>
Date: Sat, 12 Dec 2026 13:22:28 +0800
Subject: [PATCH wireless-next v2 1/2] wifi: mt7601u: write
 MT_BEACON_TIME_CFG on TSF enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-mt7601u-ap-mode-v2-1-32e4d22f832b@proton.me>
References: <20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me>
In-Reply-To: <20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me>
To: Jakub Kicinski <kuba@kernel.org>
Cc: Felix Fietkau <nbd@nbd.name>, Johannes Berg <johannes@sipsolutions.net>, 
 Kalle Valo <kvalo@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797052949; l=1287;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=bg02VXDFABtu3VrlCqOSLTqYRBHXExiM+L5EkCn8/m0=;
 b=Np1876hAhjDLJqG7vGyLzRr/rPt1CbmYfpOeAA0tHxQsp98h6ZCA9z4dgPQUESEvF0NLtEo03
 ij+3bux1ej+B3FTIZrYcYWXOuS/q+BAu6waSBtyOqhcyAQNwsDylaa0
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When enabling the TSF timer in mt7601u_mac_config_tsf(), the updated
MT_BEACON_TIME_CFG value is computed in a local variable and never
written back to hardware.

Write the configured value to MT_BEACON_TIME_CFG and select STA
infrastructure sync mode (SYNC_MODE = 1) rather than free-running
AP mode (SYNC_MODE = 3) for the existing STA path.

Fixes: c869f77d6abb ("add mt7601u driver")
Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
 drivers/net/wireless/mediatek/mt7601u/mac.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt7601u/mac.c b/drivers/net/wireless/mediatek/mt7601u/mac.c
index ca9cf628e..e88980024 100644
--- a/drivers/net/wireless/mediatek/mt7601u/mac.c
+++ b/drivers/net/wireless/mediatek/mt7601u/mac.c
@@ -280,8 +280,10 @@ void mt7601u_mac_config_tsf(struct mt7601u_dev *dev, bool enable, int interval)
 	val &= ~MT_BEACON_TIME_CFG_INTVAL;
 	val |= FIELD_PREP(MT_BEACON_TIME_CFG_INTVAL, interval << 4) |
 		MT_BEACON_TIME_CFG_TIMER_EN |
-		MT_BEACON_TIME_CFG_SYNC_MODE |
+		FIELD_PREP(MT_BEACON_TIME_CFG_SYNC_MODE, 1) |
 		MT_BEACON_TIME_CFG_TBTT_EN;
+
+	mt7601u_wr(dev, MT_BEACON_TIME_CFG, val);
 }
 
 static void mt7601u_check_mac_err(struct mt7601u_dev *dev)

-- 
2.56.1

