From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:21:55 +0000
Subject: [PATCH] scsi: ufs: exynos: Fix APB clock divider calculation in
 exynos_ufs_get_clk_info()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-ufs-exynos-apb-div-v1-1-830247870683@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz7WUBIJQr1J1SMCAGQKKCwJF3
 J0Uxjf8n0AoMgm8iwSRNhaeQ4Z+FdCOLgyE3GWDUabWRje49oK0H2EWdIvHjjdsnDJU1aW3ykI
 Ol0g97/f0830sq5+o/f1PcJ4XXbJVVXYAAAA=
X-Change-ID: 20261218-ufs-exynos-apb-div-8a02e463b505
To: krzk@kernel.org, James.Bottomley@HansenPartnership.com, mkp@kernel.org, 
 alim.akhtar@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-scsi@vger.kernel.org, 
 peter.griffin@linaro.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607314; l=3467;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=JXtxwJeUY+5I5Mr7nHg2k+YEig9IZ77XtUwR+HD2DsY=;
 b=NE+7P7wDHuCXsUsNOcv4Us9FOYCyyrDyqgv//WS1OPrBZ9UT8FdE9HcVcsgjzxAxQZ7E5iDod
 Pva4STZtFonBiNJmYuAoMsu+bdaidHx4W/6NJ5mzbwvypPRSIp/iU87
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In exynos_ufs_get_clk_info(), the EXYNOS_UFS_OPT_HAS_APB_CLK_CTRL loop
repeatedly divides pclk_rate in place by (div + 1), computing
core_clk / (div + 1)! instead of core_clk / (div + 1). Whenever a divider
of 3 or greater (div >= 2) is needed, ufs->pclk_rate is underestimated
relative to the hardware divider programmed into HCI_UNIPRO_APB_CLK_CTRL,
skewing downstream PHY timing calculations or rejecting valid clock rates.

In addition, the loop does not clamp div to the 4-bit UNIPRO_APB_CLK_MASK
field, and returning 0 early when clk_list_head is empty (or allowing a
zero clock rate) leaves ufs->pclk_rate as 0 and leads to a division by
zero in exynos_ufs_calc_time_cntr().

Divide from the original core_clk_rate on each step, cap div at
UNIPRO_APB_CLK_MASK, drop the silent success on an empty clock list so
the existing missing-clock error path runs, and reject zero clock rates.

Fixes: 55f4b1f73631 ("scsi: ufs: ufs-exynos: Add UFS host support for Exynos SoCs")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
scsi: ufs: exynos: Fix APB clock divider calculation in exynos_ufs_get_clk_info()
---
 drivers/ufs/host/ufs-exynos.c | 28 ++++++++++++++++------------
 1 file changed, 16 insertions(+), 12 deletions(-)

diff --git a/drivers/ufs/host/ufs-exynos.c b/drivers/ufs/host/ufs-exynos.c
index 265e014..9173ff0 100644
--- a/drivers/ufs/host/ufs-exynos.c
+++ b/drivers/ufs/host/ufs-exynos.c
@@ -46,7 +46,9 @@
 #define UFS_SW_RST_MASK		(UFS_UNIPRO_SW_RST | UFS_LINK_SW_RST)
 #define HCI_DATA_REORDER	0x60
 #define HCI_UNIPRO_APB_CLK_CTRL	0x68
-#define UNIPRO_APB_CLK(v, x)	(((v) & ~0xF) | ((x) & 0xF))
+#define UNIPRO_APB_CLK_MASK	0xF
+#define UNIPRO_APB_CLK(v, x)	\
+	(((v) & ~UNIPRO_APB_CLK_MASK) | ((x) & UNIPRO_APB_CLK_MASK))
 #define HCI_AXIDMA_RWDATA_BURST_LEN	0x6C
 #define WLU_EN			BIT(31)
 #define WLU_BURST_LEN(x)	((x) << 27 | ((x) & 0xF))
@@ -545,14 +547,11 @@ static int exynos_ufs_get_clk_info(struct exynos_ufs *ufs)
 	struct ufs_hba *hba = ufs->hba;
 	struct list_head *head = &hba->clk_list_head;
 	struct ufs_clk_info *clki;
-	unsigned long pclk_rate;
+	unsigned long pclk_rate, core_clk_rate;
 	u32 f_min, f_max;
 	u8 div = 0;
 	int ret = 0;
 
-	if (list_empty(head))
-		goto out;
-
 	list_for_each_entry(clki, head, list) {
 		if (!IS_ERR(clki->clk)) {
 			if (!strcmp(clki->name, "core_clk"))
@@ -569,18 +568,23 @@ static int exynos_ufs_get_clk_info(struct exynos_ufs *ufs)
 	}
 
 	ufs->mclk_rate = clk_get_rate(ufs->clk_unipro_main);
-	pclk_rate = clk_get_rate(ufs->clk_hci_core);
+	core_clk_rate = clk_get_rate(ufs->clk_hci_core);
+	if (!ufs->mclk_rate || !core_clk_rate) {
+		dev_err(hba->dev, "invalid clock rates: mclk %lu, core %lu\n",
+			ufs->mclk_rate, core_clk_rate);
+		ret = -EINVAL;
+		goto out;
+	}
+
+	pclk_rate = core_clk_rate;
 	f_min = ufs->pclk_avail_min;
 	f_max = ufs->pclk_avail_max;
 
 	if (ufs->opts & EXYNOS_UFS_OPT_HAS_APB_CLK_CTRL) {
-		do {
-			pclk_rate /= (div + 1);
-
-			if (pclk_rate <= f_max)
-				break;
+		while (pclk_rate > f_max && div < UNIPRO_APB_CLK_MASK) {
 			div++;
-		} while (pclk_rate >= f_min);
+			pclk_rate = core_clk_rate / (div + 1);
+		}
 	}
 
 	if (unlikely(pclk_rate < f_min || pclk_rate > f_max)) {

---
base-commit: 00edba4a8aa4fc8723df0e41f9217b2e99e95c2e
change-id: 20261218-ufs-exynos-apb-div-8a02e463b505

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

