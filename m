From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Date: Thu, 10 Dec 2026 02:35:58 +0000
Subject: [PATCH 2/2] wifi: mt76: mt7925: fix endianness and bounds check in
 CLC BE control rules
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mt7925-clc-big-endian-v1-2-a902b472a7e3@gmail.com>
References: <20261210-mt7925-clc-big-endian-v1-0-a902b472a7e3@gmail.com>
In-Reply-To: <20261210-mt7925-clc-big-endian-v1-0-a902b472a7e3@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 stable@vger.kernel.org, Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796870156; l=2651;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=hczK0PRq/gfF42Q/w4/mnYfXI0GkJYbman1xWupoSik=;
 b=wqD1PcbE+Syij+Z/21m8lKXn6cH9xJYBYKqY+DD3XYb2w6rxxB07tQ7ecjGe4xakpHn6nXjJQ
 M1AC+/xJCiQBrVioy0h3dD5b/0QwAtUJ5w9LzcESAzSLvbl9rbfeQgJ
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct mt7925_clc_rule_v2 stores its terminator flag in little-endian byte
order inside the firmware CLC blob, but declared flag as a native u32 and
tested it directly with BIT(0) in an unbounded while (1) loop inside
mt7925_regd_be_ctrl().

On big-endian hosts, a little-endian flag value of 1 (01 00 00 00) is read
as 0x01000000, so BIT(0) is never set and the loop walks past the end of
the allocated CLC buffer until an accidental alpha2 match or memory fault.

Annotate struct mt7925_clc_rule_v2::flag as __le32, convert it with
le32_to_cpu(), and bound the iteration against le32_to_cpu(clc->len) as
already done in mt7925_regd_query_regdb().

Fixes: f0317215b367 ("wifi: mt76: mt7925: add EHT control support based on the CLC data")
Cc: stable@vger.kernel.org
Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
 drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h | 2 +-
 drivers/net/wireless/mediatek/mt76/mt7925/regd.c   | 7 ++++---
 2 files changed, 5 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
index 030f8e4..9811da8 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h
@@ -179,7 +179,7 @@ enum {
 };
 
 struct mt7925_clc_rule_v2 {
-	u32 flag;
+	__le32 flag;
 	u8 alpha2[2];
 	u8 rsv[10];
 } __packed;
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/regd.c b/drivers/net/wireless/mediatek/mt76/mt7925/regd.c
index 57f1736..4c18f43 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/regd.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/regd.c
@@ -34,7 +34,7 @@ void mt7925_regd_be_ctrl(struct mt792x_dev *dev, u8 *alpha2)
 	struct mt7925_clc *clc;
 	bool old = dev->has_eht, new = true;
 	u32 mtcl_conf = mt792x_acpi_get_mtcl_conf(&dev->phy, alpha2);
-	u8 *pos;
+	u8 *pos, *last_pos;
 
 	if (mtcl_conf != MT792X_ACPI_MTCL_INVALID &&
 	    (((mtcl_conf >> 4) & 0x3) == 0)) {
@@ -47,8 +47,9 @@ void mt7925_regd_be_ctrl(struct mt792x_dev *dev, u8 *alpha2)
 
 	clc = (struct mt7925_clc *)phy->clc[MT792x_CLC_BE_CTRL];
 	pos = clc->data;
+	last_pos = pos + le32_to_cpu(clc->len) - sizeof(*clc);
 
-	while (1) {
+	while (pos + sizeof(*rule) <= last_pos) {
 		rule = (struct mt7925_clc_rule_v2 *)pos;
 
 		if (rule->alpha2[0] == alpha2[0] &&
@@ -58,7 +59,7 @@ void mt7925_regd_be_ctrl(struct mt792x_dev *dev, u8 *alpha2)
 		}
 
 		/* Check the last one */
-		if (rule->flag & BIT(0))
+		if (le32_to_cpu(rule->flag) & BIT(0))
 			break;
 
 		pos += sizeof(*rule);

-- 
2.56.1

