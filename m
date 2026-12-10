From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Thu, 10 Dec 2026 02:35:57 +0000
Subject: [PATCH 1/2] wifi: mt76: mt7925: fix endianness of CLC segment
 offset and length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mt7925-clc-big-endian-v1-1-a902b472a7e3@gmail.com>
References: <20261210-mt7925-clc-big-endian-v1-0-a902b472a7e3@gmail.com>
In-Reply-To: <20261210-mt7925-clc-big-endian-v1-0-a902b472a7e3@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 stable@vger.kernel.org, Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796870156; l=3870;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=z7gigltugD/zW80KX6bPgJlb/KbUMIOLtqPZDARlkDQ=;
 b=wK6TeFmz+7JG2l2P6xrUW2Jitqff930uY27TROfrYgEy5Lnk9ASkw/1VI9Bly8XTRlzFm6bnM
 C6rngyKLLsQClOoX160JZDJYAI9VchlLb7jTckfLhh2LFUn1N0oMJ1O
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CLC blob embedded in MT7925 firmware stores struct mt7925_clc_segment
offset and len fields in little-endian byte order, matching the __le32
clc->len field in struct mt7925_clc and the existing le32_to_cpu() read of
the first segment offset in __mt7925_mcu_set_clc().

Because offset and len were declared as native u32 and used without
le32_to_cpu(), big-endian hosts read byte-swapped values (for example,
0x00001432 -> 0x32140000 and 0x00000296 -> 0x96020000 for the world "00"
domain). Truncating the swapped length via cpu_to_le16() collapses
req.size to 0 so __mt76_mcu_msg_alloc() allocates only sizeof(req), and
the subsequent skb_put_data() copies from a wild offset with a
multi-gigabyte length, causing an immediate kernel oops/panic on probe:

  BUG: Unable to handle kernel data access on read at 0xf6848028
  Oops: Kernel access of bad area, sig: 11 [#1]
  BE PAGE_SIZE=4K SMP NR_CPUS=2 Freescale P2020
  Workqueue: events mt7925_mac_init [mt7925_common]
  DEAR: f6848028  GPR09: 32140000  GPR21: 96020000  GPR25: c4708028
  NIP [c001b60c] memcpy+0x68/0x10c
  Call Trace:
    mt7925_mcu_set_clc+0x54/0xe4 [mt7925_common]
    mt7925_mcu_regd_update+0xf4/0x2f0 [mt7925_common]
    wiphy_regulatory_register+0x8c/0xac [cfg80211]

Annotate struct mt7925_clc_segment offset and len as __le32 and convert
both with le32_to_cpu() in __mt7925_mcu_set_clc().

Tested on a 32-bit big-endian PowerPC router (Turris 1.0, Freescale P2020)
with an MT7925B22M (14c3:7925) PCIe card: modprobe mt7925e with
disable_clc=N and subsequent regulatory switches (iw reg set GB) now
succeed cleanly across 2.4/5/6 GHz bands.

Closes: https://github.com/openwrt/mt76/issues/1056
Fixes: c948b5da6bbe ("wifi: mt76: mt7925: add Mediatek Wi-Fi7 driver for mt7925 chips")
Cc: stable@vger.kernel.org
Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
 drivers/net/wireless/mediatek/mt76/mt7925/mcu.c    | 9 ++++++---
 drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h | 4 ++--
 2 files changed, 8 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c b/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
index 05a2df5..03e8ff7 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/mcu.c
@@ -3852,6 +3852,7 @@ __mt7925_mcu_set_clc(struct mt792x_dev *dev, u8 *alpha2,
 		.idx = idx,
 		.env = env_cap,
 	};
+	u32 seg_len, seg_offset;
 	int ret, valid_cnt = 0;
 	u8 *pos, *last_pos;
 
@@ -3875,15 +3876,17 @@ __mt7925_mcu_set_clc(struct mt792x_dev *dev, u8 *alpha2,
 		memcpy(req.alpha2, rule->alpha2, 2);
 		memcpy(req.type, rule->type, 2);
 
-		req.size = cpu_to_le16(seg->len);
-		req.len = cpu_to_le16(sizeof(req) + seg->len - 4);
+		seg_len = le32_to_cpu(seg->len);
+		seg_offset = le32_to_cpu(seg->offset);
+		req.size = cpu_to_le16(seg_len);
+		req.len = cpu_to_le16(sizeof(req) + seg_len - 4);
 		dev->phy.clc_chan_conf = clc->ver == 1 ? 0xff : rule->flag;
 		skb = __mt76_mcu_msg_alloc(&dev->mt76, &req,
 					   le16_to_cpu(req.size) + sizeof(req),
 					   sizeof(req), GFP_KERNEL);
 		if (!skb)
 			return -ENOMEM;
-		skb_put_data(skb, clc->data + seg->offset, seg->len);
+		skb_put_data(skb, clc->data + seg_offset, seg_len);
 
 		ret = mt76_mcu_skb_send_msg(&dev->mt76, skb,
 					    MCU_UNI_CMD(SET_POWER_LIMIT),
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
index 07c5072..030f8e4 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
@@ -195,8 +195,8 @@ struct mt7925_clc_rule {
 struct mt7925_clc_segment {
 	u8 idx;
 	u8 rsv1[3];
-	u32 offset;
-	u32 len;
+	__le32 offset;
+	__le32 len;
 	u8 rsv2[4];
 } __packed;
 

-- 
2.56.1

