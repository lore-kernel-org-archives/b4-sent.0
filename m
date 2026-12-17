From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Thu, 17 Dec 2026 19:45:19 +0800
Subject: [PATCH mt76] wifi: mt76: mt7996: fix out-of-bounds read in
 mt7996_txbf_stat_read_phy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-mt7996-txbf-bw-index-v1-1-c5554fa9905a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAE7LI2sC/22MQQ7CIBBFr9LM2kkEU7Bexbhg6NSOiWgALUnTu
 wu6dfl+3n8rJI7CCU7dCpHfkuQRKqhdB3524cooY2XQe22UVhbv2Q6DwVxoQlpQwsgFe8dOHYi
 tOjLU6zPyJOWbPUN9GLj81vSiG/vcis0jlxgpuuDnNv1tNwe27QP5yxPRqgAAAA==
X-Change-ID: 20261217-mt7996-txbf-bw-index-5aea13be718e
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, Sean Wang <sean.wang@mediatek.com>, 
 linux-mediatek@lists.infradead.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-arm-kernel@lists.infradead.org, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797507919; l=1634;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=gBB+YHMg3Y+TrsT/OiTz5xWV9OVSHPJ0DlGHV/8GCus=;
 b=DyEfpaz1MGIzxCbheSfv/vMyajNdmXKLKtoDxVln3SMkcoXANzfd7RBx8YOht7+pJAHCaeqdH
 Ngzrg7vXWqQBsT/QH9BItGN9ehZJ6prb38k+j+ApDrWJUaP1dJDDp/c
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7996_txbf_stat_read_phy() prints bw[mib->tx_bf_rx_fb_bw]. The index
is the 3-bit BW field of the MT_ETBF_RX_FB_CONT register, but bw[] has
five entries. A value of 5 to 7 reads past the array, and the pointer
read there is passed to %s. A register that reads as all ones gives 7.

Print "unknown" for a value without an entry.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 98686cd21624 ("wifi: mt76: mt7996: add driver for MediaTek Wi-Fi 7 (802.11be) devices")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/mediatek/mt76/mt7996/debugfs.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/debugfs.c b/drivers/net/wireless/mediatek/mt76/mt7996/debugfs.c
index ed8ad5652197..71948bb25014 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/debugfs.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/debugfs.c
@@ -479,7 +479,8 @@ mt7996_txbf_stat_read_phy(struct mt7996_phy *phy, struct seq_file *s)
 		   mib->tx_bf_rx_fb_ht_cnt);
 
 	seq_printf(s, "%s, NC: %d, NR: %d\n",
-		   bw[mib->tx_bf_rx_fb_bw],
+		   mib->tx_bf_rx_fb_bw < ARRAY_SIZE(bw) ?
+		   bw[mib->tx_bf_rx_fb_bw] : "unknown",
 		   mib->tx_bf_rx_fb_nc_cnt,
 		   mib->tx_bf_rx_fb_nr_cnt);
 

---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261217-mt7996-txbf-bw-index-5aea13be718e

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

