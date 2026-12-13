From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:49 +0530
Subject: [PATCH 1/3] spmi: mtk-pmif: Scan all RCS interrupt status
 registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-spmi-v1-1-1a034162f18d@yahoo.com>
References: <20261213-aries-spmi-v1-0-1a034162f18d@yahoo.com>
In-Reply-To: <20261213-aries-spmi-v1-0-1a034162f18d@yahoo.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Hsin-Hsiung Wang <hsin-hsiung.wang@mediatek.com>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150829; l=2532;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=9gSYgvejoh32DHAHPIh1eHTD+RGsbnWWiHE+FbNHoKo=;
 b=UZKQKtp3Dg2rVcG94QFYOS8XUSqg6BRcaL86/N7RjV2oG/eJytzT2C/hF79wF2tNTlw9QF1n+
 PFHJigPbu2uAUcnEj+1+RGKFLvoTg+McupsyBfZZRSEFpAyPzeYjfQv
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RCS interrupt handler only scans the SPMI_SLV_x_EINT registers
between irq_min_sid / 4 and irq_max_sid / 4. These limits are only
updated when an interrupt of a slave is translated, i.e. when a consumer
maps it, so until then only the first register is scanned.

A slave whose RCS interrupt is pending before its driver mapped one
(for example because the bootloader left it pending), or a slave that
has no driver at all, is then never seen by the handler. Its bank is
never acknowledged, and as the RCS interrupt is level triggered it is
raised again as soon as the handler returns IRQ_NONE, until the
spurious interrupt detector disables it.

The handler already acknowledges the banks of the slaves that have no
mapped or enabled interrupt: scan all four status registers so that it
gets to see them, and drop irq_min_sid and irq_max_sid.

Fixes: ab1b3469fc28 ("spmi: mtk-pmif: Implement Request Capable Slave (RCS) interrupt")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/spmi/spmi-mtk-pmif.c | 17 +----------------
 1 file changed, 1 insertion(+), 16 deletions(-)

diff --git a/drivers/spmi/spmi-mtk-pmif.c b/drivers/spmi/spmi-mtk-pmif.c
index 36329eec2bdd..067dd468f8b5 100644
--- a/drivers/spmi/spmi-mtk-pmif.c
+++ b/drivers/spmi/spmi-mtk-pmif.c
@@ -63,8 +63,6 @@ struct pmif_bus {
 	int irq;
 	struct clk_bulk_data clks[PMIF_MAX_CLKS];
 	size_t nclks;
-	u8 irq_min_sid;
-	u8 irq_max_sid;
 	u16 irq_en;
 	raw_spinlock_t	lock;
 };
@@ -495,17 +493,10 @@ static irqreturn_t mtk_spmi_irq_thread(int irq, void *data)
 {
 	struct pmif_bus *pbus = data;
 	struct pmif *arb = to_mtk_pmif(pbus->ctrl);
-	u8 regidx_min, regidx_max;
 	bool irq_handled = false;
 	unsigned int i;
 
-	regidx_min = pbus->irq_min_sid / 4;
-	regidx_min += SPMI_SLV_3_0_EINT;
-
-	regidx_max = pbus->irq_max_sid / 4;
-	regidx_max += SPMI_SLV_3_0_EINT;
-
-	for (i = regidx_min; i <= regidx_max; i++) {
+	for (i = SPMI_SLV_3_0_EINT; i <= SPMI_SLV_F_C_EINT; i++) {
 		u32 val = mtk_spmi_readl(arb, pbus, i);
 
 		while (val) {
@@ -601,12 +592,6 @@ static int mtk_spmi_rcs_irq_translate(struct irq_domain *d, struct irq_fwspec *f
 	*out_hwirq = intspec[0];
 	*out_type = intspec[2] & IRQ_TYPE_SENSE_MASK;
 
-	if (pbus->irq_min_sid > intspec[0])
-		pbus->irq_min_sid = intspec[0];
-
-	if (pbus->irq_max_sid < intspec[0])
-		pbus->irq_max_sid = intspec[0];
-
 	dev_dbg(dev, "Found SPMI IRQ %u (map: 0x%lx)\n", intspec[0], *out_hwirq);
 
 	return 0;

-- 
2.56.1

