From: Igor Velkov <iav@iav.lv>
Date: Thu, 03 Dec 2026 22:59:21 +0000
Subject: [PATCH v3 1/2] clk: rockchip: rk3568: Select an SD/SDIO parent for
 any rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-rk3568-sdmmc-clk-v3-1-8dc993f6078f@iav.lv>
References: <20261203-rk3568-sdmmc-clk-v3-0-8dc993f6078f@iav.lv>
In-Reply-To: <20261203-rk3568-sdmmc-clk-v3-0-8dc993f6078f@iav.lv>
To: Quentin Schulz <u-boot@0leil.net>, Jonas Karlman <jonas@kwiboo.se>
Cc: Peng Fan <peng.fan@nxp.com>, Jaehoon Chung <jh80.chung@samsung.com>, 
 Tanmay Kathpalia <tanmay.kathpalia@altera.com>, 
 Lukasz Majewski <lukma@nabladev.com>, Tom Rini <trini@konsulko.com>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Elaine Zhang <zhangqing@rock-chips.com>, 
 Massimo Pegorer <massimo.pegorer+oss@gmail.com>, 
 u-boot@lists.u-boot-project.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1725; i=iav@iav.lv;
 h=from:subject:message-id; bh=J6rP/N9dlHJV/Uzz958Qh1OsiGdERMZhBpxspBatbAE=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmCX7zecjS51j6/Usn3ba0Ob6oG/w2nmOeHmqMtp5ROl
 uaXZv3aUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACZytp+RYcLC+gdH2XVLIjJ2
 89ldPZVu9trW5amzpqH+ydluDSvzuxj+KexsctSYvnvxqeq8Vgf3o4yH1mmd7LdkdzmT8ef8du9
 UFgA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rk3568_sdmmc_set_clk() accepts the rates of its six parents and four
rates near them, and fails for any other. The next patch makes
rockchip_dw_mmc request twice the card clock, which is 800 kHz for the
400 kHz identification clock.

Select the fastest parent not above the requested rate, or the slowest
one. The rates accepted so far get the same parent as before.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/clk/rockchip/clk_rk3568.c | 29 ++++++++---------------------
 1 file changed, 8 insertions(+), 21 deletions(-)

diff --git a/drivers/clk/rockchip/clk_rk3568.c b/drivers/clk/rockchip/clk_rk3568.c
index 181917cf92a..6578b38ec08 100644
--- a/drivers/clk/rockchip/clk_rk3568.c
+++ b/drivers/clk/rockchip/clk_rk3568.c
@@ -1450,32 +1450,19 @@ static ulong rk3568_sdmmc_set_clk(struct rk3568_clk_priv *priv,
 	struct rk3568_cru *cru = priv->cru;
 	int src_clk;
 
-	switch (rate) {
-	case OSC_HZ:
-	case 26 * MHz:
-	case 25 * MHz:
-		src_clk = CLK_SDMMC_SEL_24M;
-		break;
-	case 400 * MHz:
+	/* Fastest parent not above the requested rate, or the slowest one */
+	if (rate >= 400 * MHz)
 		src_clk = CLK_SDMMC_SEL_400M;
-		break;
-	case 300 * MHz:
+	else if (rate >= 300 * MHz)
 		src_clk = CLK_SDMMC_SEL_300M;
-		break;
-	case 100 * MHz:
+	else if (rate >= 100 * MHz)
 		src_clk = CLK_SDMMC_SEL_100M;
-		break;
-	case 52 * MHz:
-	case 50 * MHz:
+	else if (rate >= 50 * MHz)
 		src_clk = CLK_SDMMC_SEL_50M;
-		break;
-	case 750 * KHz:
-	case 400 * KHz:
+	else if (rate >= OSC_HZ)
+		src_clk = CLK_SDMMC_SEL_24M;
+	else
 		src_clk = CLK_SDMMC_SEL_750K;
-		break;
-	default:
-		return -ENOENT;
-	}
 
 	switch (clk_id) {
 	case HCLK_SDMMC0:

-- 
2.43.0

