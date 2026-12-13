From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:44 +0530
Subject: [PATCH 2/6] pmdomain: mediatek: Support extra SRAM bank enable
 bits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pmdomain-v1-2-325880e0685d@yahoo.com>
References: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
In-Reply-To: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=2777;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=il2XhknnyZYMk97rXTkDTYnw7j6WRODZgSH4Qy2xBg0=;
 b=Lmn/FlpEhKGUHr+auxlSoUqVXKTkFHeLJkseIjtvqrERuwkQHN/l3dQoMvSyHsZf5Zab3Jppn
 WHS6ow1NdjFBhaj9rKno/bVgzc4OvdW8cg4Je/pdXMvEfbXFe0/fg+R
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SRAM of the MT6983 VCP domain is split into banks, which have their
own enable bits in a separate SPM register in addition to the usual
SRAM_PDN bits of the domain.

Add an optional register offset and mask for them, set before the SRAM
is powered on and cleared before it is powered off.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pmdomain/mediatek/mtk-pm-domains.c | 15 +++++++++++++++
 drivers/pmdomain/mediatek/mtk-pm-domains.h |  4 ++++
 2 files changed, 19 insertions(+)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index 6ec77ed0dd66..29759aee5107 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -146,6 +146,13 @@ static int scpsys_sram_enable(struct scpsys_domain *pd)
 	unsigned int tmp;
 	int ret;
 
+	if (pd->data->sram_bank_bits) {
+		ret = regmap_set_bits(scpsys->base, pd->data->sram_bank_offs,
+				      pd->data->sram_bank_bits);
+		if (ret)
+			return ret;
+	}
+
 	if (MTK_SCPD_CAPS(pd, MTK_SCPD_SRAM_PDN_INVERTED)) {
 		regmap_set_bits(scpsys->base, pd->data->ctl_offs, pd->data->sram_pdn_bits);
 		expected_ack = pdn_ack;
@@ -175,6 +182,14 @@ static int scpsys_sram_disable(struct scpsys_domain *pd)
 	u32 expected_ack, pdn_ack = pd->data->sram_pdn_ack_bits;
 	struct scpsys *scpsys = pd->scpsys;
 	unsigned int tmp;
+	int ret;
+
+	if (pd->data->sram_bank_bits) {
+		ret = regmap_clear_bits(scpsys->base, pd->data->sram_bank_offs,
+					pd->data->sram_bank_bits);
+		if (ret)
+			return ret;
+	}
 
 	if (MTK_SCPD_CAPS(pd, MTK_SCPD_SRAM_ISO)) {
 		regmap_set_bits(scpsys->base, pd->data->ctl_offs, PWR_SRAM_CLKISO_BIT);
diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.h b/drivers/pmdomain/mediatek/mtk-pm-domains.h
index 45da83e9d649..a6ea5b343bf7 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.h
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.h
@@ -160,6 +160,8 @@ enum scpsys_mtcmos_type {
  * @ctl_offs: The offset for main power control register.
  * @sram_pdn_bits: The mask for sram power control bits.
  * @sram_pdn_ack_bits: The mask for sram power control acked bits.
+ * @sram_bank_offs: Offset of the additional SRAM bank enable register.
+ * @sram_bank_bits: Active-high enable bits for additional SRAM banks.
  * @ext_buck_iso_offs: The offset for external buck isolation
  * @ext_buck_iso_mask: The mask for external buck isolation
  * @caps: The flag for active wake-up action.
@@ -173,6 +175,8 @@ struct scpsys_domain_data {
 	int ctl_offs;
 	u32 sram_pdn_bits;
 	u32 sram_pdn_ack_bits;
+	u32 sram_bank_offs;
+	u32 sram_bank_bits;
 	int ext_buck_iso_offs;
 	u32 ext_buck_iso_mask;
 	u16 caps;

-- 
2.56.1

