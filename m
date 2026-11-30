From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 22:01:48 +0000
Subject: [PATCH 4/5] mmc: meson_gx_mmc: support DDR52 on boards that ask
 for it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-n2-emmc-adj-ddr52-v1-4-95dbefeda608@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4399; i=iav@iav.lv;
 h=from:subject:message-id; bh=1uN3+J6fL5vjLHJOOiJRcuPuG1Y1El5YPcWfjAwKX5A=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8n0K+fvC6mnql/N2G2p8rZv5cpWsrVhXBI1V/XSav5
 1OHC4dwRykLgxgXg6yYIsuEQxq3MpZc/evvYf4AZg4rE8gQBi5OAZjI88sMf6WeOcvI7qjZ3bLU
 Sz7e9qEer2vQ/oO73s82PZv+Q/J+biUjw7dTd7eeNzK6zp6ncPSjjqT0IfPGpEh/448rFka9t3H
 jZwIA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mmc_of_parse() turns "mmc-ddr-1_8v" into the MMC_DDR_52 host capability
and the MMC core tries DDR52 before high speed 52 MHz mode. The driver
never set CFG_DDR, so these attempts always failed; on ODROID-N2 the core
ends up in high speed mode.

When the core selects a DDR mode, set CFG_DDR while the clock is stopped
and double the module clock, as the Linux driver does.

Without the U-Boot-only "u-boot,mmc-ddr52" property on the controller
node, drop MMC_DDR_52 from the host capabilities, so the core does not
try DDR52 on boards that did not ask for it. Boards without the property
lose only the failed DDR52 attempts. DDR52 is tested only on ODROID-N2
and N2+. SPL does not use DDR52 either way.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 .../mmc/amlogic,meson-gx-mmc.txt                   |  6 ++++++
 drivers/mmc/meson_gx_mmc.c                         | 24 +++++++++++++++++-----
 drivers/mmc/meson_gx_mmc.h                         |  1 +
 3 files changed, 26 insertions(+), 5 deletions(-)

diff --git a/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt b/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt
index 7f7ca5e2b97..25ada6f2a95 100644
--- a/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt
+++ b/doc/device-tree-bindings/mmc/amlogic,meson-gx-mmc.txt
@@ -13,8 +13,14 @@ Optional properties:
   module clock) at the rates in use. Without this property the driver does
   not write the ADJUST register.
 
+* u-boot,mmc-ddr52: boolean, let the driver use the DDR52 mode that
+  "mmc-ddr-1_8v" or "mmc-ddr-1_2v" declares. In DDR modes the module clock
+  is twice the card clock. Without this property the driver does not use
+  DDR52.
+
 Example:
 
 &sd_emmc_c {
 	amlogic,adj-delay = <4>;
+	u-boot,mmc-ddr52;
 };
diff --git a/drivers/mmc/meson_gx_mmc.c b/drivers/mmc/meson_gx_mmc.c
index 9139f88c2dc..8ca56e041fb 100644
--- a/drivers/mmc/meson_gx_mmc.c
+++ b/drivers/mmc/meson_gx_mmc.c
@@ -49,23 +49,26 @@ static void meson_mmc_config_clock(struct mmc *mmc)
 {
 	struct meson_mmc_plat *pdata = mmc->priv;
 	uint32_t meson_mmc_clk = 0;
-	unsigned int clk, clk_src, clk_div;
+	unsigned int clk, clk_src, clk_div, rate;
 	u32 cfg;
 
 	if (!mmc->clock)
 		return;
 
+	/* DDR modes need a module clock of twice the card clock */
+	rate = mmc->ddr_mode ? mmc->clock * 2 : mmc->clock;
+
 	/* TOFIX This should use the proper clock taken from DT */
 
 	/* 1GHz / CLK_MAX_DIV = 15,9 MHz */
-	if (mmc->clock > 16000000) {
+	if (rate > 16000000) {
 		clk = SD_EMMC_CLKSRC_DIV2;
 		clk_src = CLK_SRC_DIV2;
 	} else {
 		clk = SD_EMMC_CLKSRC_24M;
 		clk_src = CLK_SRC_24M;
 	}
-	clk_div = DIV_ROUND_UP(clk, mmc->clock);
+	clk_div = DIV_ROUND_UP(clk, rate);
 
 	/*
 	 * SM1 SoCs doesn't work fine over 50MHz with CLK_CO_PHASE_180
@@ -89,10 +92,16 @@ static void meson_mmc_config_clock(struct mmc *mmc)
 	meson_mmc_clk |= clk_src;
 	meson_mmc_clk |= clk_div;
 
-	/* As in Linux: stop the clock while the rate changes */
+	/* As in Linux: stop the clock, then set the DDR mode and the rate */
 	cfg = meson_read(mmc, MESON_SD_EMMC_CFG) | CFG_STOP_CLOCK;
 	meson_write(mmc, cfg, MESON_SD_EMMC_CFG);
 
+	if (mmc->ddr_mode)
+		cfg |= CFG_DDR;
+	else
+		cfg &= ~CFG_DDR;
+	meson_write(mmc, cfg, MESON_SD_EMMC_CFG);
+
 	if (pdata->adjust)
 		meson_write(mmc, pdata->adjust, pdata->adjust_reg);
 
@@ -384,8 +393,13 @@ static int meson_mmc_probe(struct udevice *dev)
 	if (ret)
 		return ret;
 
+	/* Use DDR52 only on the boards that ask for it */
+	if (!dev_read_bool(dev, "u-boot,mmc-ddr52"))
+		cfg->host_caps &= ~MMC_MODE_DDR_52MHz;
+
 	if (IS_ENABLED(CONFIG_SPL_BUILD)) {
-		cfg->host_caps &= ~(MMC_MODE_HS_52MHz | MMC_MODE_HS);
+		cfg->host_caps &= ~(MMC_MODE_HS_52MHz | MMC_MODE_HS |
+				    MMC_MODE_DDR_52MHz);
 		cfg->f_max = 6000000; /* 6 MHz */
 		cfg->b_max = 127; /* max 128 - 1 block */
 	}
diff --git a/drivers/mmc/meson_gx_mmc.h b/drivers/mmc/meson_gx_mmc.h
index 54d7381a0ad..9ed9a75bb19 100644
--- a/drivers/mmc/meson_gx_mmc.h
+++ b/drivers/mmc/meson_gx_mmc.h
@@ -46,6 +46,7 @@ enum meson_gx_mmc_compatible {
 #define   CFG_BUS_WIDTH_1		0
 #define   CFG_BUS_WIDTH_4		1
 #define   CFG_BUS_WIDTH_8		2
+#define   CFG_DDR			BIT(2)
 #define   CFG_BL_LEN_MASK		GENMASK(7, 4)
 #define   CFG_BL_LEN_SHIFT		4
 #define   CFG_BL_LEN_512		(9 << 4)

-- 
2.43.0

