From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 00:35:01 +0530
Subject: [PATCH] spmi: mtk-pmif: Acknowledge RCS interrupts after their
 nested handler
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-spmi-rcs-ack-v1-1-33323d404e0b@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3USQct3igtxM3aLkYt3E5GwgNjS0NDQ0sUwyTVMCaiwoSk3LrAA
 bGh0L4ReXJmWlJpeATFKqrQUAVKtSpHYAAAA=
X-Change-ID: 20261213-aries-spmi-rcs-ack-ac1191149b5f
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Abel Vesa <abel.vesa@oss.qualcomm.com>, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797102300; l=3455;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=CGNEyS5XotlfOZsBnOXYeix6Vxee5WvNSAVSD6RuiY0=;
 b=R/bKe5WrrmwMZaqYfCE1umAUTRmk2/9GQz3kQ2Ve4rFsjYm6iIopyBo8B6fA8ICueEq/Vo9gK
 cys+pveZ85dBWhIo4sS2KERLSJx+3LRARDx2Ihj/FS/iM162EH3jjJA
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since the RCS interrupt was converted to a threaded handler dispatching
to nested interrupts, the child interrupts are handled by
handle_nested_irq(), which only runs the action of the child interrupt:
it does not go through the irq_chip flow, so .irq_eoi() is never called.

That callback was what cleared the bank of the SID in the
SPMI_SLV_x_EINT registers. The bank now stays set after the device
driver has handled and cleared its own interrupt, and as the RCS
interrupt is level triggered, it fires again immediately and forever.
On the OnePlus Pad (MT6983), the interrupt of the MT6363 PMIC fired
100000 times in the first four seconds of boot, until the spurious
interrupt detector disabled it, taking the power key down with it.

Acknowledge the bank in the thread handler once the nested handler has
returned, and drop the now unused .irq_eoi() callback.

Fixes: b05a50e2bd26 ("spmi: mtk-pmif: Convert RCS interrupt to threaded nested handler")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Tested on the OnePlus Pad (MT6983, MT6363 + MT6373 + MT6685 on the SPMI
bus) on next-20261211, with the MediaTek SPMI PMIC MFD driver (v12) on
top, converted to request its RCS interrupt as a threaded nested one: with
this patch, the PMIC interrupts (power key, RTC alarm) work, including as
wakeup sources from s2idle, and the storm is gone.

I used an LLM-based coding assistant to help debug this and write the
patch; I reviewed and tested it on hardware.
---
 drivers/spmi/spmi-mtk-pmif.c | 22 +++++++---------------
 1 file changed, 7 insertions(+), 15 deletions(-)

diff --git a/drivers/spmi/spmi-mtk-pmif.c b/drivers/spmi/spmi-mtk-pmif.c
index 36329eec2bdd..7e22a44dd092 100644
--- a/drivers/spmi/spmi-mtk-pmif.c
+++ b/drivers/spmi/spmi-mtk-pmif.c
@@ -529,6 +529,13 @@ static irqreturn_t mtk_spmi_irq_thread(int irq, void *data)
 			}
 
 			handle_nested_irq(virq);
+
+			/*
+			 * Nested handlers bypass the irq_chip flow, so there is no
+			 * .irq_eoi for them: acknowledge the bank here, after
+			 * the device driver acknowledged its own interrupt.
+			 */
+			mtk_spmi_writel(arb, pbus, bank_mask, i);
 			irq_handled = true;
 		}
 	}
@@ -536,20 +543,6 @@ static irqreturn_t mtk_spmi_irq_thread(int irq, void *data)
 	return irq_handled ? IRQ_HANDLED : IRQ_NONE;
 }
 
-static void mtk_spmi_rcs_irq_eoi(struct irq_data *d)
-{
-	struct pmif_bus *pbus = irq_data_get_irq_chip_data(d);
-	struct pmif *arb = to_mtk_pmif(pbus->ctrl);
-	irq_hw_number_t irq = irqd_to_hwirq(d);
-	unsigned int reg, shift;
-
-	/* There are four interrupts (8 bits each) per register */
-	reg = SPMI_SLV_3_0_EINT + d->hwirq / 4;
-	shift = (irq % 4) * 8;
-
-	mtk_spmi_writel(arb, pbus, PMIF_RCS_IRQ_MASK << shift, reg);
-}
-
 static void mtk_spmi_rcs_irq_enable(struct irq_data *d)
 {
 	struct pmif_bus *pbus = irq_data_get_irq_chip_data(d);
@@ -575,7 +568,6 @@ static int mtk_spmi_rcs_irq_set_wake(struct irq_data *d, unsigned int on)
 
 static const struct irq_chip mtk_spmi_rcs_irq_chip = {
 	.name			= "spmi_rcs",
-	.irq_eoi		= mtk_spmi_rcs_irq_eoi,
 	.irq_enable		= mtk_spmi_rcs_irq_enable,
 	.irq_disable		= mtk_spmi_rcs_irq_disable,
 	.irq_set_wake		= mtk_spmi_rcs_irq_set_wake,

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-spmi-rcs-ack-ac1191149b5f

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

