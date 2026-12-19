From: Igor Velkov <iav@iav.lv>
Date: Sat, 19 Dec 2026 06:29:42 +0000
Subject: [PATCH] PCI: meson: Raise N_FTS and advertise the matching L0s
 exit latency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-pci-meson-n-fts-v1-1-65985ef811c3@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQ5AMBBA0avIrE2iRamriEXLYBZKOiIScXeN5
 Vv8/4BQZBLosgciXSy8hwSVZzCuLiyEPCWDLrRRWln0FR4j40ayBww4n4LekitNQ21tLKTwiDT
 z/U/74X0/NFNKyWQAAAA=
X-Change-ID: 20261219-b4-pci-meson-n-fts-b9ea367e8569
To: Yue Wang <yue.wang@Amlogic.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-pci@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Lucas Tanure <tanure@linux.com>, stable@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3845; i=iav@iav.lv;
 h=from:subject:message-id; bh=qqjujkx2gY1HOiWjW3A0vjKQtmUGw5AzKlZnsTQTNNI=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNlqKtH3dv75nW4zVfm4xJTMxZ6Rxvvb/ad9Wq8eKzPh4
 J/tNoeyOkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEtCQZGebOYjv2b7KpUbuW
 mXSkxdobuXWLVivFaJ3iP5s+Oa3oUSAjw6rEO53d2p95DKYzu5jYXt9u5OaQXRsTzujBUX9/+j9
 XBgA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver leaves N_FTS, the number of Fast Training Sequences the Root
Port needs to get out of L0s, at the hardware default of 44.  On
ODROID-HC4 (SM1, ASM1061 SATA behind the port, 5 GT/s x1) the link then
drops when ASPM L0s and L1 are both on: rebinding ahci, which resets the
SATA ports, loses the ASM1061 after 2 to 17 rounds, until it gets PERST#.
Since v6.18 the ASPM core turns both states on by default on devicetree
platforms if both ends of the link support them.

More FTS make the loss rarer: it came in rounds 6 and 11 with 128, in
round 101 with 192, and not at all in 1700 rounds with 255.  Set 255, the
maximum, as pcie-dw-rockchip does.

255 FTS take about 2 us at 5 GT/s, but the Root Port advertises an L0s
exit latency of 512 ns to 1 us.  Advertise 2 us to 4 us, which is what
the RK3568 Root Port reports, so that the ASPM core leaves L0s off for an
endpoint that accepts less.  The ASM1061 accepts at most 1 us, so
ODROID-HC4 now runs with L1 only.

Fixes: 9c0ef6d34fdb ("PCI: amlogic: Add the Amlogic Meson PCIe controller driver")
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
This is the N_FTS change that the cover letter of the meson PCIe suspend
series v3 mentions; it does not depend on that series.

The 1700 rounds with 255 were run with L0s on and the old latency.  With
this patch L0s stays off on ODROID-HC4: 200 rebinds, then 3 s2idle, 5
suspend-to-RAM and 3 hibernation cycles (on top of the suspend series),
no loss and no error in AER.

With L0s on, the Root Port logged a Replay Timer Timeout in every round I
checked, with N_FTS 44, 128, 192 and 255, and with 255 mostly a replay
number rollover too; with L1 alone there was none.  I do not know which
end of the link is at fault.

Tested on one board with one endpoint, at 5 GT/s only.  I have no G12A,
G12B or AXG board to try it on.  If you have one and see a device drop
off the link with ASPM on, please try this patch.

Yue, which N_FTS does Amlogic recommend for this controller?
---
 drivers/pci/controller/dwc/pci-meson.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/drivers/pci/controller/dwc/pci-meson.c b/drivers/pci/controller/dwc/pci-meson.c
index fcfdd032d925..37d3a6780b93 100644
--- a/drivers/pci/controller/dwc/pci-meson.c
+++ b/drivers/pci/controller/dwc/pci-meson.c
@@ -287,6 +287,22 @@ static void meson_set_max_rd_req_size(struct meson_pcie *mp, int size)
 	dw_pcie_writel_dbi(pci, offset + PCI_EXP_DEVCTL, val);
 }
 
+static void meson_set_l0s_exit_latency(struct meson_pcie *mp)
+{
+	struct dw_pcie *pci = &mp->pci;
+	u8 offset = dw_pcie_get_pcie_cap(pci);
+	u32 val;
+
+	dw_pcie_dbi_ro_wr_en(pci);
+
+	/* 2us to 4us: 255 FTS take 2us at 5 GT/s */
+	val = dw_pcie_readl_dbi(pci, offset + PCI_EXP_LNKCAP);
+	FIELD_MODIFY(PCI_EXP_LNKCAP_L0SEL, &val, 0x6);
+	dw_pcie_writel_dbi(pci, offset + PCI_EXP_LNKCAP, val);
+
+	dw_pcie_dbi_ro_wr_dis(pci);
+}
+
 static int meson_pcie_start_link(struct dw_pcie *pci)
 {
 	struct meson_pcie *mp = to_meson_pcie(pci);
@@ -346,6 +362,7 @@ static int meson_pcie_host_init(struct dw_pcie_rp *pp)
 	pp->bridge->ops = &meson_pci_ops;
 
 	meson_set_max_rd_req_size(mp, MAX_READ_REQ_SIZE);
+	meson_set_l0s_exit_latency(mp);
 
 	return 0;
 }
@@ -373,6 +390,9 @@ static int meson_pcie_probe(struct platform_device *pdev)
 	pci = &mp->pci;
 	pci->dev = dev;
 	pci->ops = &dw_pcie_ops;
+	/* With the default N_FTS of 44 the link can drop with L0s and L1 on */
+	pci->n_fts[0] = 255; /* Gen1 */
+	pci->n_fts[1] = 255; /* Gen2 */
 	pci->pp.ops = &meson_pcie_host_ops;
 	pci->num_lanes = 1;
 

---
base-commit: 42afe1f0e3020f9235be74e308c649a25470ac51
change-id: 20261219-b4-pci-meson-n-fts-b9ea367e8569

Best regards,
-- 
Igor Velkov <iav@iav.lv>

