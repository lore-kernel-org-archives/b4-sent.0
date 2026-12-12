From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 12 Dec 2026 11:19:50 +0300
Subject: [PATCH v5 2/7] PCI: dwc: Allow a host to reuse a configured link
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-cs7542-pcie-v5-2-896fa694d6f6@gmail.com>
References: <20261212-b4-cs7542-pcie-v5-0-896fa694d6f6@gmail.com>
In-Reply-To: <20261212-b4-cs7542-pcie-v5-0-896fa694d6f6@gmail.com>
To: Manivannan Sadhasivam <mani@kernel.org>, Vinod Koul <vkoul@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jingoo Han <jingoohan1@gmail.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 Krzysztof Wilczynski <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Stephen Boyd <sboyd@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, linux-pci@vger.kernel.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797063589; l=3472;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=94agvtKvSEfQXa+XUMgtzv1W79mAf+uFe09ngsc0EHg=;
 b=99zBuusNcoDnjp3MoKujNBENVFLQN7bulJsLlXRAskA06xha3G9AQtKiHahdj6lZdEOgzJvnh
 Jfl6DumyAFKCjL7QmAx8Ig85LKz4JPOnroZhSJ3++J1Suaf66tdvZwg
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A Root Port can outlive its software bus when the endpoint shares a
reset with devices on other controllers. Reprogramming the width and
speed or retraining that link can leave the endpoint inaccessible.

Let host drivers explicitly opt in to keeping the existing link
settings while rebuilding windows and interrupt routing. Require the
link to be up before scanning. Keep the usual training and timeout
policy for all other hosts.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/pci/controller/dwc/pcie-designware-host.c | 26 ++++++++++++++++-------
 drivers/pci/controller/dwc/pcie-designware.h      |  2 ++
 2 files changed, 20 insertions(+), 8 deletions(-)

diff --git a/drivers/pci/controller/dwc/pcie-designware-host.c b/drivers/pci/controller/dwc/pcie-designware-host.c
index 1d076bb62783..00ae5215f493 100644
--- a/drivers/pci/controller/dwc/pcie-designware-host.c
+++ b/drivers/pci/controller/dwc/pcie-designware-host.c
@@ -656,17 +656,23 @@ int dw_pcie_host_init(struct dw_pcie_rp *pp)
 		goto err_remove_edma;
 
 	if (!dw_pcie_link_up(pci)) {
+		if (pp->link_preconfigured) {
+			ret = -ENOLINK;
+			goto err_remove_edma;
+		}
+
 		ret = dw_pcie_start_link(pci);
 		if (ret)
 			goto err_remove_edma;
 	}
 
 	/*
-	 * Only fail on timeout error. Other errors indicate the device may
-	 * become available later, so continue without failing.
+	 * Normally only fail on timeout. Other errors indicate the device may
+	 * become available later, so continue without failing. A retained
+	 * link must already be up before scanning the bus.
 	 */
 	ret = dw_pcie_wait_for_link(pci);
-	if (ret == -ETIMEDOUT)
+	if (ret == -ETIMEDOUT || (ret && pp->link_preconfigured))
 		goto err_stop_link;
 
 	ret = pci_host_probe(bridge);
@@ -1133,7 +1139,8 @@ int dw_pcie_setup_rc(struct dw_pcie_rp *pp)
 	 */
 	dw_pcie_dbi_ro_wr_en(pci);
 
-	dw_pcie_setup(pci);
+	if (!pp->link_preconfigured)
+		dw_pcie_setup(pci);
 
 	dw_pcie_msi_init(pp);
 
@@ -1162,7 +1169,8 @@ int dw_pcie_setup_rc(struct dw_pcie_rp *pp)
 
 	dw_pcie_hide_unsupported_l1ss(pci);
 
-	dw_pcie_config_presets(pp);
+	if (!pp->link_preconfigured)
+		dw_pcie_config_presets(pp);
 	/*
 	 * If the platform provides its own child bus config accesses, it means
 	 * the platform uses its own address translation component rather than
@@ -1179,9 +1187,11 @@ int dw_pcie_setup_rc(struct dw_pcie_rp *pp)
 	/* Program correct class for RC */
 	dw_pcie_writew_dbi(pci, PCI_CLASS_DEVICE, PCI_CLASS_BRIDGE_PCI);
 
-	val = dw_pcie_readl_dbi(pci, LINK_WIDTH_SPEED_CTRL);
-	val |= SPEED_CHANGE;
-	dw_pcie_writel_dbi(pci, LINK_WIDTH_SPEED_CTRL, val);
+	if (!pp->link_preconfigured) {
+		val = dw_pcie_readl_dbi(pci, LINK_WIDTH_SPEED_CTRL);
+		val |= SPEED_CHANGE;
+		dw_pcie_writel_dbi(pci, LINK_WIDTH_SPEED_CTRL, val);
+	}
 
 	dw_pcie_dbi_ro_wr_dis(pci);
 
diff --git a/drivers/pci/controller/dwc/pcie-designware.h b/drivers/pci/controller/dwc/pcie-designware.h
index 6d788aa00011..279787049e37 100644
--- a/drivers/pci/controller/dwc/pcie-designware.h
+++ b/drivers/pci/controller/dwc/pcie-designware.h
@@ -443,6 +443,8 @@ struct dw_pcie_rp {
 	bool			use_imsi_rx:1;
 	bool			keep_rp_msi_en:1;
 	bool			cfg0_io_shared:1;
+	/* Register a host on a live link without reprogramming link settings. */
+	bool			link_preconfigured:1;
 	u64			cfg0_base;
 	void __iomem		*va_cfg0_base;
 	u32			cfg0_size;

-- 
2.53.0

