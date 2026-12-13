From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:40 +0530
Subject: [PATCH v2 2/3] pinctrl: mediatek: eint: Size the instance tables
 by the highest index
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pinctrl-v2-2-73445c27e3f6@yahoo.com>
References: <20261213-aries-pinctrl-v2-0-73445c27e3f6@yahoo.com>
In-Reply-To: <20261213-aries-pinctrl-v2-0-73445c27e3f6@yahoo.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Alexander Letuchiy <asalde.le1@gmail.com>, Sean Wang <sean.wang@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180638; l=3586;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=azj4idgp518g9ml1lZQwjEbMynYstgakmWi3VKphDl4=;
 b=XVfaGljf2cXEA712yu67snX4d1FbvxBnZVjNHzv5zguCVoiB7DqRFW/MlwADIiGywdzm/EPJp
 asH1hPS9hF+CbePcRyX2vAGRyOhb7NdAaE5uKn3X5VBCkUynJ9xkxg6
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_eint_do_init() sizes the per-instance pin tables by counting the pins
of each EINT instance. That assumes the indices within an instance are
contiguous, which they are not on the MT6983: its instance 4 has eleven
pins, with indices up to 17. The pin_list entries of the highest indices
are then written past the end of their table.

Size each table by the highest index used in the instance instead. The
indices without a pin are left as holes in the table: mark them with
MTK_EINT_NO_PIN instead of the 0 that kzalloc() left there, which is a
valid pin number, and have the interrupt handler mask and acknowledge a
status bit with no pin behind it, or past the last pin of the instance,
instead of handing it to EINT 0. Nothing else changes on the SoCs whose
indices are contiguous.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pinctrl/mediatek/mtk-eint.c | 35 +++++++++++++++++++++++++++++++----
 1 file changed, 31 insertions(+), 4 deletions(-)

diff --git a/drivers/pinctrl/mediatek/mtk-eint.c b/drivers/pinctrl/mediatek/mtk-eint.c
index 1ee1ec309f38..43d8c470ce33 100644
--- a/drivers/pinctrl/mediatek/mtk-eint.c
+++ b/drivers/pinctrl/mediatek/mtk-eint.c
@@ -73,6 +73,9 @@ const unsigned int debounce_time_mt6878[] = {
 };
 EXPORT_SYMBOL_GPL(debounce_time_mt6878);
 
+/* pin_list[] entry for an index with no pin behind it */
+#define MTK_EINT_NO_PIN		U16_MAX
+
 static void __iomem *mtk_eint_get_offset(struct mtk_eint *eint,
 					 unsigned int eint_num,
 					 unsigned int offset)
@@ -371,6 +374,23 @@ static void mtk_eint_irq_handler(struct irq_desc *desc)
 				shift = __ffs(status);
 				status &= ~BIT(shift);
 				mask = BIT(shift);
+
+				/*
+				 * An index with no pin behind it, from a hole
+				 * in the instance or past its last pin: mask
+				 * and ack it, there is nobody to hand it to.
+				 */
+				if (shift + j >= eint->base_pin_num[i] ||
+				    eint->pin_list[i][shift + j] == MTK_EINT_NO_PIN) {
+					reg = eint->base[i] + port * 4;
+					writel_relaxed(mask, reg + eint->regs->mask_set);
+					writel(mask, reg + eint->regs->ack);
+					dev_warn_ratelimited(eint->dev,
+							     "spurious EINT, instance %u index %u\n",
+							     i, shift + j);
+					continue;
+				}
+
 				eint_num = eint->pin_list[i][shift + j];
 
 				/*
@@ -557,7 +577,13 @@ int mtk_eint_do_init(struct mtk_eint *eint, struct mtk_eint_pin *eint_pin)
 			inst = eint->pins[i].instance;
 			if (inst >= eint->nbase)
 				continue;
-			eint->base_pin_num[inst]++;
+			/*
+			 * The indices within an instance are not necessarily
+			 * contiguous, size the per-instance tables by the
+			 * highest one.
+			 */
+			eint->base_pin_num[inst] = max_t(u16, eint->base_pin_num[inst],
+							 eint->pins[i].index + 1);
 		}
 	} else {
 		size = eint->hw->ap_num * sizeof(struct mtk_eint_pin);
@@ -589,9 +615,10 @@ int mtk_eint_do_init(struct mtk_eint *eint, struct mtk_eint_pin *eint_pin)
 		goto err_cur_mask;
 
 	for (i = 0; i < eint->nbase; i++) {
-		eint->pin_list[i] = devm_kzalloc(eint->dev,
-						 eint->base_pin_num[i] * sizeof(**eint->pin_list),
-						 GFP_KERNEL);
+		eint->pin_list[i] = devm_kmalloc_array(eint->dev, eint->base_pin_num[i],
+						       sizeof(**eint->pin_list), GFP_KERNEL);
+		if (eint->pin_list[i])
+			memset16(eint->pin_list[i], MTK_EINT_NO_PIN, eint->base_pin_num[i]);
 		port = DIV_ROUND_UP(eint->base_pin_num[i], 32);
 		eint->wake_mask[i] = devm_kzalloc(eint->dev,
 						  port * sizeof(**eint->wake_mask),

-- 
2.56.1

