From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Mon, 28 Dec 2026 09:47:16 -0600
Subject: [PATCH] phy: qcom: qmp-pcie: Fix init of PHYs with serdes tables
 per mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-qmp-pcie-mode-serdes-v1-1-79a8e4cc834c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIOEMmsC/yXMQQ6CQAxG4auQrm3CNIGIVzEuYPqjNQHGqRoTw
 t0Zdfkt3lvJkQ1Op2qljLe5LXNBOFQUb/18BZsWk9TSBpEjP6bEKRp4WhRcaoWzNj0ktGPodKC
 SpozRPr/t+fK3v4Y74vP7om3bAetYpdp4AAAA
X-Change-ID: 20261228-qmp-pcie-mode-serdes-d5ae216f19db
To: Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: Manivannan Sadhasivam <mani@kernel.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-phy@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472835; l=2750;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=8ctq6zQvX2q4dnnPHOv3imkaGepoRQ5ncMKsHI0my3I=;
 b=d0s0s3o/RTDnoHmhoi82F7Xw8dVr7fvuCF3O4JVSbzlLwTK+3tI7DZVmXMn0OkwyWa4LkwAND
 jfgvOH8UVFFBLXgMAW2rPWxD1lIwk1s4L7asOh4Wd6VDWX42RKKwQZL
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qmp_pcie_init() returns -ENODATA with "Init sequence not available" when
cfg->tbls has no serdes table. The gen3x2 PHY of the SAR2130P has none
there: its serdes tables differ between Root Complex and Endpoint mode,
so they are in cfg->tbls_rc and cfg->tbls_ep.

The check is skipped only for a PHY that has a "phy_nocsr" reset and was
started by the boot loader. sar2130p.dtsi describes no such reset, so
since the check was added the init of this PHY fails every time, before
it touches the hardware.

Accept a serdes table in the tables of the mode in use as well.

Fixes: 0cc22f5a861c ("phy: qcom: qmp-pcie: Add PHY register retention support")
Cc: stable@vger.kernel.org
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
Found on a router with an SDX72, of the SDX75 family. Its gen3x2 PHY has
its serdes tables per mode too; the patch that adds it is not merged yet.

This version is only compile tested. A backport to 6.18 ran on that
router: without the fix the init of the gen3x2 PHY fails with the message
above, with it the PHY brings up a link at 2.5 GT/s. Not tested on a
SAR2130P; that part comes from reading the driver and sar2130p.dtsi.

This work was written with Claude, an AI coding assistant, from the
analysis to the text.
---
 drivers/phy/qualcomm/phy-qcom-qmp-pcie.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c b/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
index 85c04c506..8a7b9a6a9 100644
--- a/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
+++ b/drivers/phy/qualcomm/phy-qcom-qmp-pcie.c
@@ -5714,9 +5714,15 @@ static int qmp_pcie_init(struct phy *phy)
 {
 	struct qmp_pcie *qmp = phy_get_drvdata(phy);
 	const struct qmp_phy_cfg *cfg = qmp->cfg;
+	const struct qmp_phy_cfg_tbls *mode_tbls;
 	void __iomem *pcs = qmp->pcs;
 	int ret;
 
+	if (qmp->mode == PHY_MODE_PCIE_RC)
+		mode_tbls = cfg->tbls_rc;
+	else
+		mode_tbls = cfg->tbls_ep;
+
 	/*
 	 * We can skip PHY initialization if all of the following conditions
 	 * are met:
@@ -5730,7 +5736,8 @@ static int qmp_pcie_init(struct phy *phy)
 		qphy_checkbits(pcs, cfg->regs[QPHY_START_CTRL], SERDES_START | PCS_START) &&
 		qphy_checkbits(pcs, cfg->regs[QPHY_PCS_POWER_DOWN_CONTROL], cfg->pwrdn_ctrl);
 
-	if (!qmp->skip_init && !cfg->tbls.serdes_num) {
+	if (!qmp->skip_init && !cfg->tbls.serdes_num &&
+	    !(mode_tbls && mode_tbls->serdes_num)) {
 		dev_err(qmp->dev, "Init sequence not available\n");
 		return -ENODATA;
 	}

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261228-qmp-pcie-mode-serdes-d5ae216f19db

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

