From: Igor Velkov <iav@iav.lv>
Date: Mon, 30 Nov 2026 22:01:47 +0000
Subject: [PATCH 3/5] mmc: meson_gx_mmc: stop the clock while changing the
 rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-n2-emmc-adj-ddr52-v1-3-95dbefeda608@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2007; i=iav@iav.lv;
 h=from:subject:message-id; bh=3gneFZ0WOPcLBd3/iI0kaalnGMnWvHtPZ5CkxaVKrzs=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNm8n4KP6fUb72sx3OxyuUu2J3hm8iX9M190k0W7mKojY
 kr+75jaUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACbC78nIcHLP+oVHK/f12Nrw
 S3YqOb07bZ5ZybGj9GWibXcxD2OIJSPDleU3TU8/LZzx/Kukxdrfao35pX/cnpZO93A/qlYU6Mf
 PDQA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

meson_mmc_config_clock() writes the CLOCK register, and ADJUST on boards
with "amlogic,adj-delay", without stopping the clock.

Set CFG_STOP_CLOCK before these writes and clear it after them.
meson_mmc_clk_set() in Linux stops the clock in the same way during the
rate change. Linux does not write ADJUST there; this driver writes it
with the clock stopped as well.

This applies to all boards and cards.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/mmc/meson_gx_mmc.c | 7 +++++++
 drivers/mmc/meson_gx_mmc.h | 1 +
 2 files changed, 8 insertions(+)

diff --git a/drivers/mmc/meson_gx_mmc.c b/drivers/mmc/meson_gx_mmc.c
index 49d16244829..9139f88c2dc 100644
--- a/drivers/mmc/meson_gx_mmc.c
+++ b/drivers/mmc/meson_gx_mmc.c
@@ -50,6 +50,7 @@ static void meson_mmc_config_clock(struct mmc *mmc)
 	struct meson_mmc_plat *pdata = mmc->priv;
 	uint32_t meson_mmc_clk = 0;
 	unsigned int clk, clk_src, clk_div;
+	u32 cfg;
 
 	if (!mmc->clock)
 		return;
@@ -88,10 +89,16 @@ static void meson_mmc_config_clock(struct mmc *mmc)
 	meson_mmc_clk |= clk_src;
 	meson_mmc_clk |= clk_div;
 
+	/* As in Linux: stop the clock while the rate changes */
+	cfg = meson_read(mmc, MESON_SD_EMMC_CFG) | CFG_STOP_CLOCK;
+	meson_write(mmc, cfg, MESON_SD_EMMC_CFG);
+
 	if (pdata->adjust)
 		meson_write(mmc, pdata->adjust, pdata->adjust_reg);
 
 	meson_write(mmc, meson_mmc_clk, MESON_SD_EMMC_CLOCK);
+
+	meson_write(mmc, cfg & ~CFG_STOP_CLOCK, MESON_SD_EMMC_CFG);
 }
 
 #if CONFIG_IS_ENABLED(DM_MMC)
diff --git a/drivers/mmc/meson_gx_mmc.h b/drivers/mmc/meson_gx_mmc.h
index 67babac123d..54d7381a0ad 100644
--- a/drivers/mmc/meson_gx_mmc.h
+++ b/drivers/mmc/meson_gx_mmc.h
@@ -54,6 +54,7 @@ enum meson_gx_mmc_compatible {
 #define   CFG_RC_CC_MASK		GENMASK(15, 12)
 #define   CFG_RC_CC_16			(4 << 12)
 #define   CFG_SDCLK_ALWAYS_ON		BIT(18)
+#define   CFG_STOP_CLOCK		BIT(22)
 #define   CFG_AUTO_CLK			BIT(23)
 
 #define MESON_SD_EMMC_STATUS		0x48

-- 
2.43.0

