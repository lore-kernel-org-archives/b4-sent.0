From: Igor Velkov <iav@iav.lv>
Date: Tue, 22 Dec 2026 05:04:09 +0000
Subject: [PATCH v3 1/2] PCI: dwc: Let drivers set the advertised L0s exit
 latency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-pci-meson-n-fts-v3-1-5f84858b41d5@iav.lv>
References: <20261222-b4-pci-meson-n-fts-v3-0-5f84858b41d5@iav.lv>
In-Reply-To: <20261222-b4-pci-meson-n-fts-v3-0-5f84858b41d5@iav.lv>
To: Yue Wang <yue.wang@Amlogic.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiko Stuebner <heiko@sntech.de>, Hanjie Lin <hanjie.lin@amlogic.com>, 
 Jingoo Han <jingoohan1@gmail.com>
Cc: linux-pci@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Lucas Tanure <tanure@linux.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Shawn Lin <shawn.lin@rock-chips.com>, linux-rockchip@lists.infradead.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2311; i=iav@iav.lv;
 h=from:subject:message-id; bh=CezJvCnTs4EPYKzdYibYcT4gv2YKZRPvvY3SRMcHOWc=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNlaLGc5ToesnGuiWnYw+s3FXt35WRU61cK7UqPXH1owN
 eV3clx6RykLgxgXg6yYIsuEQxq3MpZc/evvYf4AZg4rE8gQBi5OAZhI5F6GPzybVCd8FLxw8XN7
 Fc8KoZhaG2/vaSfkZJ89UO97rmvdd4aR4c/mBSedff+ukTtbHlXCkylSF2Eyi9Hk8eyrS0J3vHw
 YwAQA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A driver can raise N_FTS through struct dw_pcie, but the L0s Exit Latency
in Link Capabilities stays at the hardware default.  A larger N_FTS makes
the exit from L0s longer, so the advertised latency can end up too low,
and the ASPM core relies on it to decide whether to enable L0s.

Add l0s_exit_latency next to n_fts and program it in dw_pcie_setup().
Zero keeps the hardware default, so nothing changes for the drivers that
do not set it.

Suggested-by: Shawn Lin <shawn.lin@rock-chips.com>
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/pci/controller/dwc/pcie-designware.c | 9 +++++++++
 drivers/pci/controller/dwc/pcie-designware.h | 1 +
 2 files changed, 10 insertions(+)

diff --git a/drivers/pci/controller/dwc/pcie-designware.c b/drivers/pci/controller/dwc/pcie-designware.c
index f7d22a7a1f4f..f6df5ba454ae 100644
--- a/drivers/pci/controller/dwc/pcie-designware.c
+++ b/drivers/pci/controller/dwc/pcie-designware.c
@@ -1270,6 +1270,7 @@ void dw_pcie_program_t_power_on(struct dw_pcie *pci, u32 t_power_on)
 
 void dw_pcie_setup(struct dw_pcie *pci)
 {
+	u8 offset;
 	u32 val;
 
 	dw_pcie_link_set_max_speed(pci);
@@ -1291,6 +1292,14 @@ void dw_pcie_setup(struct dw_pcie *pci)
 		dw_pcie_writel_dbi(pci, LINK_WIDTH_SPEED_CTRL, val);
 	}
 
+	/* Configure the advertised L0s Exit Latency */
+	if (pci->l0s_exit_latency) {
+		offset = dw_pcie_get_pcie_cap(pci);
+		val = dw_pcie_readl_dbi(pci, offset + PCI_EXP_LNKCAP);
+		FIELD_MODIFY(PCI_EXP_LNKCAP_L0SEL, &val, pci->l0s_exit_latency);
+		dw_pcie_writel_dbi(pci, offset + PCI_EXP_LNKCAP, val);
+	}
+
 	if (dw_pcie_cap_is(pci, CDM_CHECK)) {
 		val = dw_pcie_readl_dbi(pci, PCIE_PL_CHK_REG_CONTROL_STATUS);
 		val |= PCIE_PL_CHK_REG_CHK_REG_CONTINUOUS |
diff --git a/drivers/pci/controller/dwc/pcie-designware.h b/drivers/pci/controller/dwc/pcie-designware.h
index f5ed1c16256e..90b45fde14cf 100644
--- a/drivers/pci/controller/dwc/pcie-designware.h
+++ b/drivers/pci/controller/dwc/pcie-designware.h
@@ -570,6 +570,7 @@ struct dw_pcie {
 	int			num_lanes;
 	int			max_link_speed;
 	u8			n_fts[2];
+	u8			l0s_exit_latency;	/* L0SEL, 0: default */
 	struct dw_edma_chip	edma;
 	phys_addr_t		edma_reg_phys;
 	resource_size_t		edma_reg_size;

-- 
2.53.0

