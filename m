From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 22:01:45 +0000
Subject: [PATCH 1/5] mmc: meson_gx_mmc: add the amlogic,adj-delay property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-n2-emmc-adj-ddr52-v1-1-95dbefeda608@iav.lv>
References: <20261130-n2-emmc-adj-ddr52-v1-0-95dbefeda608@iav.lv>
In-Reply-To: <20261130-n2-emmc-adj-ddr52-v1-0-95dbefeda608@iav.lv>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Sean Anderson <sanderson@brivo.com>, u-boot-amlogic@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Peng Fan <peng.fan@nxp.com>, 
 Jaehoon Chung <jh80.chung@samsung.com>, 
 Tanmay Kathpalia <tanmay.kathpalia@altera.com>, Nick Xie <nick@khadas.com>, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5444; i=iav@iav.lv;
 h=from:subject:message-id; bh=jsih/rD8qrFaeQbK4GaG07JTGe5Ha8wHN0LmNnOGyqc=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8n4K+2W+S2Wg85e/hj4Kx08wEHs95x+nEePjorD3dK
 z2SknvWdpSyMIhxMciKKbJMOKRxK2PJ1b/+HuYPYOawMoEMYeDiFICJzDdl+O+eUH9YeRbXh9Zv
 23gMQzYrHCy+w5v59JSdYjGnbNOn85WMDG+3rz2yNm6qpWFW7brcJxvfHD+wduWf8ipm5nse777
 ++8oKAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver does not write the ADJUST register, so input resampling stays
as the previous boot stage left it.

Add a U-Boot-only "amlogic,adj-delay" property. When a controller node
has it, write ADJUST with ADJ_EN set and the value as ADJ_DELAY each time
the driver programs the clock. The other ADJUST bits are written as zero.
ADJ_DELAY counts cycles of the controller source clock: 1 GHz for card
clocks above 16 MHz, 24 MHz otherwise. Reject a value that does not fit
the field. Without the property the driver does not write ADJUST.

ADJUST is at offset 0x08 on GX and at 0x0c on the other SoCs, as in the
Linux driver. Give "amlogic,meson-axg-mmc" its own driver data to tell
the two apart.

Linux enables resampling only from its HS200/UHS tuning and turns it off
in legacy, high speed and DDR52 modes (meson_mmc_check_resampling()).
This driver has no tuning, hence a fixed value from the devicetree.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 .../mmc/amlogic,meson-gx-mmc.txt                   | 20 ++++++++++++++++++
 drivers/mmc/meson_gx_mmc.c                         | 24 +++++++++++++++++++++-
 drivers/mmc/meson_gx_mmc.h                         |  8 ++++++++
 3 files changed, 51 insertions(+), 1 deletion(-)

diff --git a/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt b/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt
new file mode 100644
index 00000000000..7f7ca5e2b97
--- /dev/null
+++ b/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt
@@ -0,0 +1,20 @@
+Amlogic SD/eMMC controller, U-Boot specific properties
+
+These properties extend the binding in
+dts/upstream/Bindings/mmc/amlogic,meson-gx-mmc.yaml.
+
+Optional properties:
+
+* amlogic,adj-delay: input resampling delay, 0..63. Each time the driver
+  programs the clock it writes the ADJUST register with ADJ_EN set, this
+  value as ADJ_DELAY and the other bits zero. The unit is one cycle of the
+  controller source clock: 1 GHz for module clocks above 16 MHz, 24 MHz
+  otherwise. Useful values are below the clock divider (source clock /
+  module clock) at the rates in use. Without this property the driver does
+  not write the ADJUST register.
+
+Example:
+
+&sd_emmc_c {
+	amlogic,adj-delay = <4>;
+};
diff --git a/drivers/mmc/meson_gx_mmc.c b/drivers/mmc/meson_gx_mmc.c
index b5b4e60d8ec..49d16244829 100644
--- a/drivers/mmc/meson_gx_mmc.c
+++ b/drivers/mmc/meson_gx_mmc.c
@@ -12,6 +12,8 @@
 #include <mmc.h>
 #include <asm/io.h>
 #include <asm/gpio.h>
+#include <dm/device_compat.h>
+#include <linux/bitfield.h>
 #include <linux/delay.h>
 #include <linux/log2.h>
 #include "meson_gx_mmc.h"
@@ -45,6 +47,7 @@ static inline void meson_write(struct mmc *mmc, uint32_t val, int offset)
 
 static void meson_mmc_config_clock(struct mmc *mmc)
 {
+	struct meson_mmc_plat *pdata = mmc->priv;
 	uint32_t meson_mmc_clk = 0;
 	unsigned int clk, clk_src, clk_div;
 
@@ -85,6 +88,9 @@ static void meson_mmc_config_clock(struct mmc *mmc)
 	meson_mmc_clk |= clk_src;
 	meson_mmc_clk |= clk_div;
 
+	if (pdata->adjust)
+		meson_write(mmc, pdata->adjust, pdata->adjust_reg);
+
 	meson_write(mmc, meson_mmc_clk, MESON_SD_EMMC_CLOCK);
 }
 
@@ -314,6 +320,7 @@ static int meson_mmc_of_to_plat(struct udevice *dev)
 {
 	struct meson_mmc_plat *pdata = dev_get_plat(dev);
 	fdt_addr_t addr;
+	u32 delay;
 
 	addr = dev_read_addr(dev);
 	if (addr == FDT_ADDR_T_NONE)
@@ -321,6 +328,21 @@ static int meson_mmc_of_to_plat(struct udevice *dev)
 
 	pdata->regbase = (void *)addr;
 
+	if (!dev_read_u32(dev, "amlogic,adj-delay", &delay)) {
+		if (delay > FIELD_MAX(ADJUST_ADJ_DELAY_MASK)) {
+			dev_err(dev, "amlogic,adj-delay %u is out of range\n",
+				delay);
+			return -EINVAL;
+		}
+
+		pdata->adjust = ADJUST_ADJ_EN |
+				FIELD_PREP(ADJUST_ADJ_DELAY_MASK, delay);
+		if (meson_gx_mmc_is_compatible(dev, MMC_COMPATIBLE_GX))
+			pdata->adjust_reg = MESON_SD_EMMC_ADJUST;
+		else
+			pdata->adjust_reg = MESON_SD_EMMC_V3_ADJUST;
+	}
+
 	return 0;
 }
 
@@ -400,7 +422,7 @@ int meson_mmc_bind(struct udevice *dev)
 
 static const struct udevice_id meson_mmc_match[] = {
 	{ .compatible = "amlogic,meson-gx-mmc", .data = MMC_COMPATIBLE_GX },
-	{ .compatible = "amlogic,meson-axg-mmc", .data = MMC_COMPATIBLE_GX },
+	{ .compatible = "amlogic,meson-axg-mmc", .data = MMC_COMPATIBLE_AXG },
 	{ .compatible = "amlogic,meson-sm1-mmc", .data = MMC_COMPATIBLE_SM1 },
 	{ /* sentinel */ }
 };
diff --git a/drivers/mmc/meson_gx_mmc.h b/drivers/mmc/meson_gx_mmc.h
index 8974b78f559..67babac123d 100644
--- a/drivers/mmc/meson_gx_mmc.h
+++ b/drivers/mmc/meson_gx_mmc.h
@@ -11,6 +11,7 @@
 
 enum meson_gx_mmc_compatible {
 	MMC_COMPATIBLE_GX,
+	MMC_COMPATIBLE_AXG,
 	MMC_COMPATIBLE_SM1,
 };
 
@@ -35,6 +36,11 @@ enum meson_gx_mmc_compatible {
 #define   CLK_TX_PHASE_270		(3 << 10)
 #define   CLK_ALWAYS_ON			BIT(24)
 
+#define MESON_SD_EMMC_ADJUST		0x08
+#define MESON_SD_EMMC_V3_ADJUST		0x0c
+#define   ADJUST_ADJ_EN			BIT(13)
+#define   ADJUST_ADJ_DELAY_MASK		GENMASK(21, 16)	/* source clock cycles */
+
 #define MESON_SD_EMMC_CFG		0x44
 #define   CFG_BUS_WIDTH_MASK		GENMASK(1, 0)
 #define   CFG_BUS_WIDTH_1		0
@@ -89,6 +95,8 @@ struct meson_mmc_plat {
 	struct mmc mmc;
 	void *regbase;
 	void *w_buf;
+	u32 adjust;	/* ADJUST value to write at adjust_reg, 0: none */
+	int adjust_reg;
 };
 
 #endif

-- 
2.43.0

