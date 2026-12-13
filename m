From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 10:23:53 +0530
Subject: [PATCH v2] spmi: mtk-pmif: Acknowledge RCS interrupts in the
 thread handler
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-spmi-rcs-ack-v2-1-0a761dabc0b8@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NwQ6CMBBEf4Xs2TVsiyZ48j8Ih1KKrAZKukgkh
 H+3xbuHObzkzcwG4gI7gVu2QXALC/sxgjplYHszPhxyGxlUrq6kSKNJOso0MAYraOwrhqgkKsr
 m0kEsTsF1/DlGq/rH8m6ezs5pKRk9y+zDerwulLy/BwshodZa6bbIC5c399X03p+tH6De9/0LS
 of00MYAAAA=
X-Change-ID: 20261213-aries-spmi-rcs-ack-ac1191149b5f
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Abel Vesa <abel.vesa@oss.qualcomm.com>, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797137632; l=4025;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=nUhVR22M23WPxdW2pYYXS/OxysNm6paW9tT5Mzlz3wI=;
 b=kpUkQVq9a99gc1RNZ41oR8z6vsuIAY9B0Vl1yllqGRMUYLfhYHo6EzU78VChjxsxCNrjadXuz
 +nPZwWZuUVqA3rHK4KCQaK/ZlrCuRPGmarnCYj4OvTVJHMWvVbdkk5J
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RCS interrupt handler never acknowledges the bank of a slave whose
interrupt it handles in the SPMI_SLV_x_EINT registers: the .irq_eoi()
callback that does it is not called by handle_level_irq(), used for the
child interrupts when the RCS interrupt was added, nor by
handle_nested_irq(), used since it became a threaded nested one. The
bank stays set after the device driver has handled and cleared its own
interrupt, and as the RCS interrupt is level triggered, it fires again
immediately and forever. On the OnePlus Pad (MT6983), the interrupt of
the MT6363 PMIC fired 100000 times in the first four seconds of boot,
until the spurious interrupt detector disabled it, taking the power key
down with it.

Acknowledge the bank in the thread handler, before calling the nested
handler, so that a request the slave sends while it is being handled is
latched again rather than lost, and drop the unused .irq_eoi() callback.

Fixes: ab1b3469fc28 ("spmi: mtk-pmif: Implement Request Capable Slave (RCS) interrupt")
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
Changes in v2:
- Acknowledge the bank before calling the nested handler, not after it,
  so that a request sent while it is handled isn't cleared with it
  (as the vendor driver does).
- .irq_eoi() was never called, not even before b05a50e2bd26: fix the
  commit message and point Fixes: at ab1b3469fc28.
- Link to v1: https://patch.msgid.link/20261213-aries-spmi-rcs-ack-v1-1-33323d404e0b@yahoo.com
---
 drivers/spmi/spmi-mtk-pmif.c | 23 ++++++++---------------
 1 file changed, 8 insertions(+), 15 deletions(-)

diff --git a/drivers/spmi/spmi-mtk-pmif.c b/drivers/spmi/spmi-mtk-pmif.c
index 36329eec2bdd..1ef94ad1f58c 100644
--- a/drivers/spmi/spmi-mtk-pmif.c
+++ b/drivers/spmi/spmi-mtk-pmif.c
@@ -528,6 +528,14 @@ static irqreturn_t mtk_spmi_irq_thread(int irq, void *data)
 				continue;
 			}
 
+			/*
+			 * Acknowledge the bank before the nested handler: an RCS
+			 * request the slave sends while it is handled is then
+			 * latched again, instead of being cleared with this one.
+			 * The interrupt is oneshot, so it stays masked until the
+			 * thread returns.
+			 */
+			mtk_spmi_writel(arb, pbus, bank_mask, i);
 			handle_nested_irq(virq);
 			irq_handled = true;
 		}
@@ -536,20 +544,6 @@ static irqreturn_t mtk_spmi_irq_thread(int irq, void *data)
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
@@ -575,7 +569,6 @@ static int mtk_spmi_rcs_irq_set_wake(struct irq_data *d, unsigned int on)
 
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

