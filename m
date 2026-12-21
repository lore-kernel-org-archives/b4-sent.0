From: Igor Velkov <iav@iav.lv>
Date: Mon, 21 Dec 2026 19:42:41 +0000
Subject: [PATCH v2] PCI: meson: Raise N_FTS and advertise the matching L0s
 exit latency
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-pci-meson-n-fts-v2-1-55d95465c3c9@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0Jm7Rin2EpZeQ/DouBUJtFCWtJoC
 He3cgCX7yX//RUSR+EEbbVC5CxJplBAHSoYRhcejHIvDOqkDCmy2J9xHgRfnKaAAf2SsLfsanP
 hRhsLZThH9vLeo7eu8ChpmeJn/8j0s39zmZDQaNto9g3RUF/F5eMzQ7dt2xepyPbCsQAAAA==
X-Change-ID: 20261219-b4-pci-meson-n-fts-b9ea367e8569
To: Yue Wang <yue.wang@Amlogic.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiko Stuebner <heiko@sntech.de>, Hanjie Lin <hanjie.lin@amlogic.com>
Cc: linux-pci@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Lucas Tanure <tanure@linux.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 linux-rockchip@lists.infradead.org, stable@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=5903; i=iav@iav.lv;
 h=from:subject:message-id; bh=VZbKPDjT8aNjIvKMQV144GSzTbguutdCg/CD/vDw/bg=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmajcbbfnyfZFz2uveB5GaNRZcrlCq15TnSryYHTt8gz
 36v+VFYRykLgxgXg6yYIsuEQxq3MpZc/evvYf4AZg4rE8gQBi5OAZhIZznDX2kTZ8Gpy/dmVjv/
 //5vZbf009d2h9fvOTvZa+6z+xtP3WRl+B9l732pgXFO6W7nlEkr3Js36YfNzNjQxHTnkKTNptw
 L7xkB
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver leaves N_FTS, the number of Fast Training Sequences the Root
Port needs to get out of L0s, at the hardware default of 44.  On
ODROID-HC4 (SM1, ASM1061 SATA behind the port, 5 GT/s x1) the link then
drops when ASPM L0s and L1 are both on: rebinding ahci, which resets the
SATA ports, loses the ASM1061 after 2 to 17 rounds, and it stays lost
until PERST#.
Since v6.18 the ASPM core turns both states on by default on devicetree
platforms if both ends of the link support them.

More FTS make the loss rarer: it came in rounds 6 and 11 with 128, in
round 101 with 192, and not at all in 1700 rounds with 255.  Set 255, the
maximum, as pcie-dw-rockchip does.

255 FTS take 4.08 us at 2.5 GT/s, but the Root Port advertises an L0s
exit latency of 512 ns to 1 us.  Advertise more than 4 us, so that the
ASPM core leaves L0s towards the Root Port off for any endpoint that sets
a limit.  The ASM1061 accepts at most 1 us; ODROID-HC4 now runs with L1
only.

Keep both values in match data, so that a controller that needs other
ones can have them.

Fixes: 9c0ef6d34fdb ("PCI: amlogic: Add the Amlogic Meson PCIe controller driver")
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Igor Velkov <iav@iav.lv>
---
This is the N_FTS change that the cover letter of the meson PCIe suspend
series v3 mentions; it does not depend on that series.

The 1700 rounds with 255 were run with L0s on and the old latency.  With
v2, L0s stays off on ODROID-HC4: 200 rebinds, then 3 s2idle, 5
suspend-to-RAM and 3 hibernation cycles (on top of the suspend series),
no loss and no error in AER.

On SM1 the common clock N_FTS field of PORT_AFAC (bits 23:16) still
reads 44 after the write; the other two N_FTS fields read 255.

The 6.18 backport needs dw_pcie_find_capability() instead of
dw_pcie_get_pcie_cap(); I will send it.

With L0s on, the Root Port logged a Replay Timer Timeout in every round I
checked, with N_FTS 44, 128, 192 and 255, and with 255 mostly a replay
number rollover too; with L1 alone there was none.  I do not know which
end of the link is at fault.

Tested on one board with one endpoint, at 5 GT/s only.  I have no G12A,
G12B or AXG board to try it on.  If you have one and see a device drop
off the link with ASPM on, please try this patch.

Yue, which N_FTS does Amlogic recommend for this controller?
---
Changes in v2:
- Keep N_FTS and the L0s exit latency in match data (Krishna)
- Advertise an L0s exit latency of more than 4 us instead of 2 us to
  4 us: 255 FTS take 4.08 us at 2.5 GT/s (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261219-b4-pci-meson-n-fts-v1-1-65985ef811c3@iav.lv
---
 drivers/pci/controller/dwc/pci-meson.c | 38 ++++++++++++++++++++++++++++++++++
 1 file changed, 38 insertions(+)

diff --git a/drivers/pci/controller/dwc/pci-meson.c b/drivers/pci/controller/dwc/pci-meson.c
index fcfdd032d925..a1c2ffcb7db3 100644
--- a/drivers/pci/controller/dwc/pci-meson.c
+++ b/drivers/pci/controller/dwc/pci-meson.c
@@ -9,6 +9,7 @@
 #include <linux/clk.h>
 #include <linux/delay.h>
 #include <linux/gpio/consumer.h>
+#include <linux/of.h>
 #include <linux/pci.h>
 #include <linux/platform_device.h>
 #include <linux/reset.h>
@@ -59,6 +60,11 @@ struct meson_pcie_rc_reset {
 	struct reset_control *apb;
 };
 
+struct meson_pcie_of_data {
+	u8 n_fts;		/* N_FTS for Gen1 and Gen2 */
+	u8 l0s_exit_latency;	/* PCI_EXP_LNKCAP_L0SEL value that covers n_fts */
+};
+
 struct meson_pcie {
 	struct dw_pcie pci;
 	void __iomem *cfg_base;
@@ -66,6 +72,7 @@ struct meson_pcie {
 	struct meson_pcie_rc_reset mrst;
 	struct gpio_desc *reset_gpio;
 	struct phy *phy;
+	const struct meson_pcie_of_data *data;
 };
 
 static struct reset_control *meson_pcie_get_reset(struct meson_pcie *mp,
@@ -287,6 +294,21 @@ static void meson_set_max_rd_req_size(struct meson_pcie *mp, int size)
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
+	val = dw_pcie_readl_dbi(pci, offset + PCI_EXP_LNKCAP);
+	FIELD_MODIFY(PCI_EXP_LNKCAP_L0SEL, &val, mp->data->l0s_exit_latency);
+	dw_pcie_writel_dbi(pci, offset + PCI_EXP_LNKCAP, val);
+
+	dw_pcie_dbi_ro_wr_dis(pci);
+}
+
 static int meson_pcie_start_link(struct dw_pcie *pci)
 {
 	struct meson_pcie *mp = to_meson_pcie(pci);
@@ -346,6 +368,7 @@ static int meson_pcie_host_init(struct dw_pcie_rp *pp)
 	pp->bridge->ops = &meson_pci_ops;
 
 	meson_set_max_rd_req_size(mp, MAX_READ_REQ_SIZE);
+	meson_set_l0s_exit_latency(mp);
 
 	return 0;
 }
@@ -370,9 +393,15 @@ static int meson_pcie_probe(struct platform_device *pdev)
 	if (!mp)
 		return -ENOMEM;
 
+	mp->data = of_device_get_match_data(dev);
+	if (!mp->data)
+		return -EINVAL;
+
 	pci = &mp->pci;
 	pci->dev = dev;
 	pci->ops = &dw_pcie_ops;
+	pci->n_fts[0] = mp->data->n_fts; /* Gen1 */
+	pci->n_fts[1] = mp->data->n_fts; /* Gen2 */
 	pci->pp.ops = &meson_pcie_host_ops;
 	pci->num_lanes = 1;
 
@@ -441,12 +470,21 @@ static void meson_pcie_remove(struct platform_device *pdev)
 	meson_pcie_power_off(mp);
 }
 
+/* With the default N_FTS of 44 the link can drop with L0s and L1 on */
+static const struct meson_pcie_of_data meson_pcie_data = {
+	.n_fts = 255,
+	/* More than 4 us: 255 FTS take 4.08 us at 2.5 GT/s */
+	.l0s_exit_latency = 0x7,
+};
+
 static const struct of_device_id meson_pcie_of_match[] = {
 	{
 		.compatible = "amlogic,axg-pcie",
+		.data = &meson_pcie_data,
 	},
 	{
 		.compatible = "amlogic,g12a-pcie",
+		.data = &meson_pcie_data,
 	},
 	{},
 };

---
base-commit: 42afe1f0e3020f9235be74e308c649a25470ac51
change-id: 20261219-b4-pci-meson-n-fts-b9ea367e8569

Best regards,
-- 
Igor Velkov <iav@iav.lv>

