From: Ben Grisdale <bengris32@protonmail.ch>
Date: Sun, 13 Dec 2026 15:26:11 +0000
Subject: [PATCH 3/5] pmdomain: mediatek: Support separate SRAM control
 registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt6797-power-domains-v1-3-2bb5854f6ed2@protonmail.ch>
References: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
In-Reply-To: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lee Jones <lee@kernel.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Matthias Brugger <mbrugger@suse.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 linux-pm@vger.kernel.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797175583; l=4462;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=evnXeu7f81KSK/ba5vak3pGxIz4IPglR4csgUZSceOc=;
 b=YWWMsFIJhQrQ7ZfT15HBbMQe2T+/wOCHRaCkG+V29zt66foQb/2ixtw0wLhvwAkWG0ngrUu7B
 BalAbHlKm4iAgm5hUwZ2tBxW1ZMCMjDcbm3qfK+LK9gSO86qUOrJiqd
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On some SoCs, a power domain's SRAM power-down and ACK bits are not
located in the main power control register.

For example, on MT6797, each MFG_COREx domain has its SRAM power-down
bits in its own control register, while the ACK bits, along with the SRAM
power-down bit for the main MFG domain reside in a shared MFG_SRAM_CON
register.

Add optional register offsets for SRAM power-down and acknowledgment,
falling back to the main power control register when unset.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 drivers/pmdomain/mediatek/mtk-pm-domains.c | 16 ++++++++++------
 drivers/pmdomain/mediatek/mtk-pm-domains.h |  6 ++++++
 2 files changed, 16 insertions(+), 6 deletions(-)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index 6ec77ed0dd66..034c9c2e99c9 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -142,20 +142,22 @@ static int scpsys_sec_infra_power_on(bool on)
 static int scpsys_sram_enable(struct scpsys_domain *pd)
 {
 	u32 expected_ack, pdn_ack = pd->data->sram_pdn_ack_bits;
+	u32 pdn_offs = pd->data->sram_pdn_offs ?: pd->data->ctl_offs;
+	u32 pdn_ack_offs = pd->data->sram_pdn_ack_offs ?: pd->data->ctl_offs;
 	struct scpsys *scpsys = pd->scpsys;
 	unsigned int tmp;
 	int ret;
 
 	if (MTK_SCPD_CAPS(pd, MTK_SCPD_SRAM_PDN_INVERTED)) {
-		regmap_set_bits(scpsys->base, pd->data->ctl_offs, pd->data->sram_pdn_bits);
+		regmap_set_bits(scpsys->base, pdn_offs, pd->data->sram_pdn_bits);
 		expected_ack = pdn_ack;
 	} else {
-		regmap_clear_bits(scpsys->base, pd->data->ctl_offs, pd->data->sram_pdn_bits);
+		regmap_clear_bits(scpsys->base, pdn_offs, pd->data->sram_pdn_bits);
 		expected_ack = 0;
 	}
 
 	/* Either wait until SRAM_PDN_ACK all 1 or 0 */
-	ret = regmap_read_poll_timeout(scpsys->base, pd->data->ctl_offs, tmp,
+	ret = regmap_read_poll_timeout(scpsys->base, pdn_ack_offs, tmp,
 				       (tmp & pdn_ack) == expected_ack,
 				       MTK_POLL_DELAY_US, MTK_POLL_TIMEOUT);
 	if (ret < 0)
@@ -173,6 +175,8 @@ static int scpsys_sram_enable(struct scpsys_domain *pd)
 static int scpsys_sram_disable(struct scpsys_domain *pd)
 {
 	u32 expected_ack, pdn_ack = pd->data->sram_pdn_ack_bits;
+	u32 pdn_offs = pd->data->sram_pdn_offs ?: pd->data->ctl_offs;
+	u32 pdn_ack_offs = pd->data->sram_pdn_ack_offs ?: pd->data->ctl_offs;
 	struct scpsys *scpsys = pd->scpsys;
 	unsigned int tmp;
 
@@ -183,15 +187,15 @@ static int scpsys_sram_disable(struct scpsys_domain *pd)
 	}
 
 	if (MTK_SCPD_CAPS(pd, MTK_SCPD_SRAM_PDN_INVERTED)) {
-		regmap_clear_bits(scpsys->base, pd->data->ctl_offs, pd->data->sram_pdn_bits);
+		regmap_clear_bits(scpsys->base, pdn_offs, pd->data->sram_pdn_bits);
 		expected_ack = 0;
 	} else {
-		regmap_set_bits(scpsys->base, pd->data->ctl_offs, pd->data->sram_pdn_bits);
+		regmap_set_bits(scpsys->base, pdn_offs, pd->data->sram_pdn_bits);
 		expected_ack = pdn_ack;
 	}
 
 	/* Either wait until SRAM_PDN_ACK all 1 or 0 */
-	return regmap_read_poll_timeout(scpsys->base, pd->data->ctl_offs, tmp,
+	return regmap_read_poll_timeout(scpsys->base, pdn_ack_offs, tmp,
 					(tmp & pdn_ack) == expected_ack,
 					MTK_POLL_DELAY_US, MTK_POLL_TIMEOUT);
 }
diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.h b/drivers/pmdomain/mediatek/mtk-pm-domains.h
index 45da83e9d649..5a384996138a 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.h
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.h
@@ -160,6 +160,10 @@ enum scpsys_mtcmos_type {
  * @ctl_offs: The offset for main power control register.
  * @sram_pdn_bits: The mask for sram power control bits.
  * @sram_pdn_ack_bits: The mask for sram power control acked bits.
+ * @sram_pdn_offs: The offset for the sram power control bits, if they are
+ *		   not in the main power control register.
+ * @sram_pdn_ack_offs: The offset for the sram power control acked bits, if
+ *		       they are not in the main power control register.
  * @ext_buck_iso_offs: The offset for external buck isolation
  * @ext_buck_iso_mask: The mask for external buck isolation
  * @caps: The flag for active wake-up action.
@@ -173,6 +177,8 @@ struct scpsys_domain_data {
 	int ctl_offs;
 	u32 sram_pdn_bits;
 	u32 sram_pdn_ack_bits;
+	int sram_pdn_offs;
+	int sram_pdn_ack_offs;
 	int ext_buck_iso_offs;
 	u32 ext_buck_iso_mask;
 	u16 caps;

-- 
2.56.0

