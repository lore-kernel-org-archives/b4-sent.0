From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 14:02:38 +0100
Subject: [PATCH v2 3/8] clk: qcom: add SM8750 GCC, TCSR, and RPMh clock
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-qcom-sm8750-support-v2-3-c3270d36bfa4@gmail.com>
References: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
In-Reply-To: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Sumit Garg <sumit.garg@oss.qualcomm.com>, Linus Walleij <linusw@kernel.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=17124;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=o9NebtDJU+EE9zfXA6X4Urb88J7XttNNs3if9Sis2Yc=;
 b=j50G0i02+LKjHGBxORhKlconDJ3y595OkoYDIglTwDdWW0HGpvc3yBb942opWKZXmn5m0/5SP
 EJaea7uwdtAB1Io1SjWI64bN2GkgU9FXQYhEwvrPkzQvAnV2YoKvKqZ
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Qualcomm SM8750 GCC, TCSRCC, and RPMh clock support using the
register offsets and frequency tables from mainline Linux
drivers/clk/qcom/gcc-sm8750.c, tcsrcc-sm8750.c, and clk-rpmh.c.

This covers USB3, UFS, QUPv3, SDCC2, and PCIe branches, resets, GDSCs,
TCSR clock reference gates, and the divided-by-2 RPMh CXO clock.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Changes in v2:
- Match the Linux SPDX identifier (GPL-2.0-only OR BSD-2-Clause)
  as requested by Sumit Garg.
- Use GATE_CLK_POLLED() for branches with a halt bit (Sumit Garg).
  Use GATE_CLK_POLLED_HWCG() for the 16 branches that support
  hardware gating in the same register.
- Propagate GCC and TCSRCC enable errors, including failures when
  enabling the USB clocks.
---
 drivers/clk/qcom/Kconfig        |   9 +
 drivers/clk/qcom/Makefile       |   1 +
 drivers/clk/qcom/clock-rpmh.c   |   1 +
 drivers/clk/qcom/clock-sm8750.c | 366 ++++++++++++++++++++++++++++++++++++++++
 4 files changed, 377 insertions(+)

diff --git a/drivers/clk/qcom/Kconfig b/drivers/clk/qcom/Kconfig
index 0d8f5028..739ccda8 100644
--- a/drivers/clk/qcom/Kconfig
+++ b/drivers/clk/qcom/Kconfig
@@ -178,6 +178,15 @@ config CLK_QCOM_SM8650
 	  on the Snapdragon SM8650 SoC. This driver supports the clocks
 	  and resets exposed by the GCC hardware block.
 
+config CLK_QCOM_SM8750
+	bool "Qualcomm SM8750 GCC"
+	select CLK_QCOM
+	select CLK_QCOM_RPMH
+	help
+	  Say Y here to enable support for the Global Clock Controller
+	  on the Snapdragon SM8750 SoC. This driver supports the clocks
+	  and resets exposed by the GCC hardware block.
+
 config CLK_QCOM_SC7180
 	bool "Qualcomm SC7180 GCC"
 	select CLK_QCOM
diff --git a/drivers/clk/qcom/Makefile b/drivers/clk/qcom/Makefile
index 73cafc3f..0771781a 100644
--- a/drivers/clk/qcom/Makefile
+++ b/drivers/clk/qcom/Makefile
@@ -26,4 +26,5 @@ obj-$(CONFIG_CLK_QCOM_SM8150) += clock-sm8150.o
 obj-$(CONFIG_CLK_QCOM_SM8250) += clock-sm8250.o
 obj-$(CONFIG_CLK_QCOM_SM8550) += clock-sm8550.o
 obj-$(CONFIG_CLK_QCOM_SM8650) += clock-sm8650.o
+obj-$(CONFIG_CLK_QCOM_SM8750) += clock-sm8750.o
 obj-$(CONFIG_CLK_QCOM_X1E80100) += clock-x1e80100.o
diff --git a/drivers/clk/qcom/clock-rpmh.c b/drivers/clk/qcom/clock-rpmh.c
index 5d01b482..d27b0807 100644
--- a/drivers/clk/qcom/clock-rpmh.c
+++ b/drivers/clk/qcom/clock-rpmh.c
@@ -50,6 +50,7 @@ static const struct udevice_id qcom_rpmh_clk_ids[] = {
 	{ .compatible = "qcom,sc7280-rpmh-clk", .data = TCXO_DIV2_RATE },
 	{ .compatible = "qcom,sm8550-rpmh-clk", .data = TCXO_DIV2_RATE },
 	{ .compatible = "qcom,sm8650-rpmh-clk", .data = TCXO_DIV2_RATE },
+	{ .compatible = "qcom,sm8750-rpmh-clk", .data = TCXO_DIV2_RATE },
 	{ }
 };
 
diff --git a/drivers/clk/qcom/clock-sm8750.c b/drivers/clk/qcom/clock-sm8750.c
new file mode 100644
index 00000000..f89c753a
--- /dev/null
+++ b/drivers/clk/qcom/clock-sm8750.c
@@ -0,0 +1,366 @@
+// SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+/*
+ * Clock drivers for Qualcomm SM8750 (GCC + TCSRCC)
+ *
+ * Register offsets and frequency tables derived from Linux mainline
+ * drivers/clk/qcom/gcc-sm8750.c and drivers/clk/qcom/tcsrcc-sm8750.c.
+ */
+
+#include <clk-uclass.h>
+#include <dm.h>
+#include <linux/delay.h>
+#include <errno.h>
+#include <asm/io.h>
+#include <linux/bug.h>
+#include <linux/bitops.h>
+#include <dt-bindings/clock/qcom,sm8750-gcc.h>
+#include <dt-bindings/clock/qcom,sm8750-tcsr.h>
+
+#include "clock-qcom.h"
+
+/* On-board TCXO */
+#define TCXO_RATE	38400000
+
+/* bi_tcxo_div2 divided after RPMh output */
+#define TCXO_DIV2_RATE	(TCXO_RATE / 2)
+
+static const struct freq_tbl ftbl_gcc_qupv3_wrap_s_clk_src[] = {
+	F(7372800, CFG_CLK_SRC_GPLL0_EVEN, 1, 384, 15625),
+	F(14745600, CFG_CLK_SRC_GPLL0_EVEN, 1, 768, 15625),
+	F(19200000, CFG_CLK_SRC_CXO, 1, 0, 0),
+	F(29491200, CFG_CLK_SRC_GPLL0_EVEN, 1, 1536, 15625),
+	F(32000000, CFG_CLK_SRC_GPLL0_EVEN, 1, 8, 75),
+	F(48000000, CFG_CLK_SRC_GPLL0_EVEN, 1, 4, 25),
+	F(51200000, CFG_CLK_SRC_GPLL0_EVEN, 1, 64, 375),
+	F(64000000, CFG_CLK_SRC_GPLL0_EVEN, 1, 16, 75),
+	F(75000000, CFG_CLK_SRC_GPLL0_EVEN, 4, 0, 0),
+	F(80000000, CFG_CLK_SRC_GPLL0_EVEN, 1, 4, 15),
+	F(96000000, CFG_CLK_SRC_GPLL0_EVEN, 1, 8, 25),
+	F(100000000, CFG_CLK_SRC_GPLL0, 6, 0, 0),
+	{ }
+};
+
+static const struct freq_tbl ftbl_gcc_sdcc2_apps_clk_src[] = {
+	F(400000, CFG_CLK_SRC_CXO, 12, 1, 4),
+	F(25000000, CFG_CLK_SRC_GPLL0_EVEN, 12, 0, 0),
+	F(37500000, CFG_CLK_SRC_GPLL0_EVEN, 8, 0, 0),
+	F(50000000, CFG_CLK_SRC_GPLL0_EVEN, 6, 0, 0),
+	F(100000000, CFG_CLK_SRC_GPLL0_EVEN, 3, 0, 0),
+	{ }
+};
+
+static const struct freq_tbl ftbl_gcc_usb30_prim_master_clk_src[] = {
+	F(66666667, CFG_CLK_SRC_GPLL0_EVEN, 4.5, 0, 0),
+	F(133333333, CFG_CLK_SRC_GPLL0, 4.5, 0, 0),
+	F(200000000, CFG_CLK_SRC_GPLL0, 3, 0, 0),
+	F(240000000, CFG_CLK_SRC_GPLL0, 2.5, 0, 0),
+	{ }
+};
+
+static const struct freq_tbl ftbl_gcc_pcie_0_aux_clk_src[] = {
+	F(19200000, CFG_CLK_SRC_CXO, 1, 0, 0),
+	{ }
+};
+
+static const struct freq_tbl ftbl_gcc_pcie_0_phy_rchng_clk_src[] = {
+	F(100000000, CFG_CLK_SRC_GPLL0_EVEN, 3, 0, 0),
+	{ }
+};
+
+static ulong sm8750_set_rate(struct clk *clk, ulong rate)
+{
+	struct msm_clk_priv *priv = dev_get_priv(clk->dev);
+	const struct freq_tbl *freq;
+
+	switch (clk->id) {
+	case GCC_QUPV3_WRAP2_S7_CLK:
+		freq = qcom_find_freq(ftbl_gcc_qupv3_wrap_s_clk_src, rate);
+		clk_rcg_set_rate_mnd(priv->base, 0x1e8b8,
+				     freq->pre_div, freq->m, freq->n, freq->src, 16);
+		return freq->freq;
+	case GCC_QUPV3_WRAP1_S3_CLK:
+		freq = qcom_find_freq(ftbl_gcc_qupv3_wrap_s_clk_src, rate);
+		clk_rcg_set_rate_mnd(priv->base, 0x182a0,
+				     freq->pre_div, freq->m, freq->n, freq->src, 16);
+		return freq->freq;
+	case GCC_SDCC2_APPS_CLK:
+		freq = qcom_find_freq(ftbl_gcc_sdcc2_apps_clk_src, rate);
+		clk_rcg_set_rate_mnd(priv->base, 0x1401c,
+				     freq->pre_div, freq->m, freq->n, freq->src, 8);
+		return freq->freq;
+	case GCC_USB30_PRIM_MASTER_CLK:
+		freq = qcom_find_freq(ftbl_gcc_usb30_prim_master_clk_src, rate);
+		clk_rcg_set_rate_mnd(priv->base, 0x39030,
+				     freq->pre_div, freq->m, freq->n, freq->src, 8);
+		return freq->freq;
+	case GCC_USB30_PRIM_MOCK_UTMI_CLK:
+		clk_rcg_set_rate(priv->base, 0x39048, 0, 0);
+		return TCXO_DIV2_RATE;
+	case GCC_USB3_PRIM_PHY_AUX_CLK_SRC:
+		clk_rcg_set_rate(priv->base, 0x39074, 0, 0);
+		return TCXO_DIV2_RATE;
+	case GCC_PCIE_0_AUX_CLK:
+		freq = qcom_find_freq(ftbl_gcc_pcie_0_aux_clk_src, rate);
+		clk_rcg_set_rate_mnd(priv->base, 0x6b084,
+				     freq->pre_div, freq->m, freq->n, freq->src, 16);
+		return freq->freq;
+	case GCC_PCIE_0_PHY_RCHNG_CLK:
+		freq = qcom_find_freq(ftbl_gcc_pcie_0_phy_rchng_clk_src, rate);
+		clk_rcg_set_rate(priv->base, 0x6b068, freq->pre_div, freq->src);
+		return freq->freq;
+	default:
+		return 0;
+	}
+}
+
+static const struct gate_clk sm8750_clks[] = {
+	GATE_CLK(GCC_AGGRE_NOC_PCIE_AXI_CLK, 0x52000, BIT(12)),
+	GATE_CLK_POLLED_HWCG(GCC_AGGRE_UFS_PHY_AXI_CLK, 0x770f0, BIT(0), 0x770f0, BIT(1)),
+	GATE_CLK(GCC_AGGRE_UFS_PHY_AXI_HW_CTL_CLK, 0x770f0, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_AGGRE_USB3_PRIM_AXI_CLK, 0x39090, BIT(0), 0x39090, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_CFG_NOC_USB3_PRIM_AXI_CLK, 0x3908c, BIT(0), 0x3908c, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_CNOC_PCIE_SF_AXI_CLK, 0x52008, BIT(6), 0x10058, BIT(1)),
+	GATE_CLK(GCC_DDRSS_PCIE_SF_QTB_CLK, 0x52000, BIT(19)),
+	GATE_CLK_POLLED(GCC_PCIE_0_AUX_CLK, 0x52008, BIT(3), 0x6b044),
+	GATE_CLK_POLLED_HWCG(GCC_PCIE_0_CFG_AHB_CLK, 0x52008, BIT(2), 0x6b040, BIT(1)),
+	GATE_CLK(GCC_PCIE_0_MSTR_AXI_CLK, 0x52008, BIT(1)),
+	GATE_CLK_POLLED(GCC_PCIE_0_PHY_RCHNG_CLK, 0x52000, BIT(22), 0x6b064),
+	GATE_CLK(GCC_PCIE_0_PIPE_CLK, 0x52008, BIT(4)),
+	GATE_CLK_POLLED_HWCG(GCC_PCIE_0_SLV_AXI_CLK, 0x52008, BIT(0), 0x6b020, BIT(1)),
+	GATE_CLK_POLLED(GCC_PCIE_0_SLV_Q2A_AXI_CLK, 0x52008, BIT(5), 0x6b01c),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_CORE_CLK, 0x52008, BIT(8), 0x23004),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S0_CLK, 0x52008, BIT(10), 0x17004),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S1_CLK, 0x52008, BIT(11), 0x17020),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S2_CLK, 0x52008, BIT(12), 0x1703c),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S3_CLK, 0x52008, BIT(13), 0x17058),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S4_CLK, 0x52008, BIT(14), 0x17074),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S5_CLK, 0x52008, BIT(15), 0x17090),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S6_CLK, 0x52008, BIT(16), 0x170ac),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S7_CLK, 0x52008, BIT(17), 0x170c8),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S8_CLK, 0x52010, BIT(14), 0x170e4),
+	GATE_CLK_POLLED(GCC_QUPV3_I2C_S9_CLK, 0x52010, BIT(15), 0x17100),
+	GATE_CLK_POLLED_HWCG(GCC_QUPV3_I2C_S_AHB_CLK, 0x52008, BIT(7), 0x23000, BIT(1)),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_CORE_2X_CLK, 0x52008, BIT(18), 0x2315c),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_CORE_CLK, 0x52008, BIT(19), 0x23148),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S0_CLK, 0x52008, BIT(22), 0x18004),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S1_CLK, 0x52008, BIT(23), 0x18140),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S2_CLK, 0x52008, BIT(24), 0x1827c),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S3_CLK, 0x52008, BIT(25), 0x18290),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S4_CLK, 0x52008, BIT(26), 0x183cc),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S5_CLK, 0x52008, BIT(27), 0x18508),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S6_CLK, 0x52008, BIT(28), 0x18644),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP1_S7_CLK, 0x52010, BIT(16), 0x18780),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_CORE_2X_CLK, 0x52010, BIT(3), 0x232b4),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_CORE_CLK, 0x52010, BIT(0), 0x232a0),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S0_CLK, 0x52010, BIT(4), 0x1e004),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S1_CLK, 0x52010, BIT(5), 0x1e140),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S2_CLK, 0x52010, BIT(6), 0x1e27c),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S3_CLK, 0x52010, BIT(7), 0x1e3b8),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S4_CLK, 0x52010, BIT(8), 0x1e4f4),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S5_CLK, 0x52010, BIT(9), 0x1e630),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S6_CLK, 0x52010, BIT(10), 0x1e76c),
+	GATE_CLK_POLLED(GCC_QUPV3_WRAP2_S7_CLK, 0x52010, BIT(17), 0x1e8a8),
+	GATE_CLK_POLLED_HWCG(GCC_QUPV3_WRAP_1_M_AHB_CLK, 0x52008, BIT(20), 0x23140, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_QUPV3_WRAP_1_S_AHB_CLK, 0x52008, BIT(21), 0x23144, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_QUPV3_WRAP_2_M_AHB_CLK, 0x52010, BIT(2), 0x23298, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_QUPV3_WRAP_2_S_AHB_CLK, 0x52010, BIT(1), 0x2329c, BIT(1)),
+	GATE_CLK_POLLED(GCC_SDCC2_AHB_CLK, 0x14014, BIT(0), 0x14014),
+	GATE_CLK_POLLED(GCC_SDCC2_APPS_CLK, 0x14004, BIT(0), 0x14004),
+	GATE_CLK_POLLED_HWCG(GCC_UFS_PHY_AHB_CLK, 0x77028, BIT(0), 0x77028, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_UFS_PHY_AXI_CLK, 0x77018, BIT(0), 0x77018, BIT(1)),
+	GATE_CLK(GCC_UFS_PHY_AXI_HW_CTL_CLK, 0x77018, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_UFS_PHY_ICE_CORE_CLK, 0x7707c, BIT(0), 0x7707c, BIT(1)),
+	GATE_CLK(GCC_UFS_PHY_ICE_CORE_HW_CTL_CLK, 0x7707c, BIT(1)),
+	GATE_CLK_POLLED_HWCG(GCC_UFS_PHY_PHY_AUX_CLK, 0x770bc, BIT(0), 0x770bc, BIT(1)),
+	GATE_CLK(GCC_UFS_PHY_PHY_AUX_HW_CTL_CLK, 0x770bc, BIT(1)),
+	GATE_CLK(GCC_UFS_PHY_RX_SYMBOL_0_CLK, 0x77030, BIT(0)),
+	GATE_CLK(GCC_UFS_PHY_RX_SYMBOL_1_CLK, 0x770d8, BIT(0)),
+	GATE_CLK(GCC_UFS_PHY_TX_SYMBOL_0_CLK, 0x7702c, BIT(0)),
+	GATE_CLK_POLLED_HWCG(GCC_UFS_PHY_UNIPRO_CORE_CLK, 0x7706c, BIT(0), 0x7706c, BIT(1)),
+	GATE_CLK(GCC_UFS_PHY_UNIPRO_CORE_HW_CTL_CLK, 0x7706c, BIT(1)),
+	GATE_CLK_POLLED(GCC_USB30_PRIM_MASTER_CLK, 0x39018, BIT(0), 0x39018),
+	GATE_CLK_POLLED(GCC_USB30_PRIM_MOCK_UTMI_CLK, 0x3902c, BIT(0), 0x3902c),
+	GATE_CLK_POLLED(GCC_USB30_PRIM_SLEEP_CLK, 0x39028, BIT(0), 0x39028),
+	GATE_CLK_POLLED(GCC_USB3_PRIM_PHY_AUX_CLK, 0x39064, BIT(0), 0x39064),
+	GATE_CLK_POLLED(GCC_USB3_PRIM_PHY_COM_AUX_CLK, 0x39068, BIT(0), 0x39068),
+	GATE_CLK(GCC_USB3_PRIM_PHY_PIPE_CLK, 0x3906c, BIT(0)),
+};
+
+static int sm8750_enable(struct clk *clk)
+{
+	struct msm_clk_priv *priv = dev_get_priv(clk->dev);
+	int ret;
+
+	switch (clk->id) {
+	case GCC_AGGRE_USB3_PRIM_AXI_CLK:
+		ret = qcom_gate_clk_en(priv, GCC_USB30_PRIM_MASTER_CLK);
+		if (ret)
+			return ret;
+		fallthrough;
+	case GCC_USB30_PRIM_MASTER_CLK:
+		ret = qcom_gate_clk_en(priv, GCC_USB3_PRIM_PHY_AUX_CLK);
+		if (ret)
+			return ret;
+		ret = qcom_gate_clk_en(priv, GCC_USB3_PRIM_PHY_COM_AUX_CLK);
+		if (ret)
+			return ret;
+		break;
+	case GCC_PCIE_0_PIPE_CLK:
+		/* GCC_PCIE_0_PIPE_CLK_SRC */
+		clk_phy_mux_enable(priv->base, 0x6b080, true);
+		break;
+	}
+
+	return qcom_gate_clk_en(priv, clk->id);
+}
+
+static const struct qcom_reset_map sm8750_gcc_resets[] = {
+	[GCC_CAMERA_BCR] = { 0x26000 },
+	[GCC_DISPLAY_BCR] = { 0x27000 },
+	[GCC_EVA_BCR] = { 0x9f000 },
+	[GCC_GPU_BCR] = { 0x71000 },
+	[GCC_PCIE_0_BCR] = { 0x6b000 },
+	[GCC_PCIE_0_LINK_DOWN_BCR] = { 0x6c014 },
+	[GCC_PCIE_0_NOCSR_COM_PHY_BCR] = { 0x6c020 },
+	[GCC_PCIE_0_PHY_BCR] = { 0x6c01c },
+	[GCC_PCIE_0_PHY_NOCSR_COM_PHY_BCR] = { 0x6c028 },
+	[GCC_PCIE_PHY_BCR] = { 0x6f000 },
+	[GCC_PCIE_PHY_CFG_AHB_BCR] = { 0x6f00c },
+	[GCC_PCIE_PHY_COM_BCR] = { 0x6f010 },
+	[GCC_PCIE_RSCC_BCR] = { 0x11000 },
+	[GCC_PDM_BCR] = { 0x33000 },
+	[GCC_QUPV3_WRAPPER_1_BCR] = { 0x18000 },
+	[GCC_QUPV3_WRAPPER_2_BCR] = { 0x1e000 },
+	[GCC_QUPV3_WRAPPER_I2C_BCR] = { 0x17000 },
+	[GCC_QUSB2PHY_PRIM_BCR] = { 0x12000 },
+	[GCC_QUSB2PHY_SEC_BCR] = { 0x12004 },
+	[GCC_SDCC2_BCR] = { 0x14000 },
+	[GCC_SDCC4_BCR] = { 0x16000 },
+	[GCC_UFS_PHY_BCR] = { 0x77000 },
+	[GCC_USB30_PRIM_BCR] = { 0x39000 },
+	[GCC_USB3_DP_PHY_PRIM_BCR] = { 0x50008 },
+	[GCC_USB3_DP_PHY_SEC_BCR] = { 0x50014 },
+	[GCC_USB3_PHY_PRIM_BCR] = { 0x50000 },
+	[GCC_USB3_PHY_SEC_BCR] = { 0x5000c },
+	[GCC_USB3PHY_PHY_PRIM_BCR] = { 0x50004 },
+	[GCC_USB3PHY_PHY_SEC_BCR] = { 0x50010 },
+	[GCC_VIDEO_BCR] = { 0x32000 },
+};
+
+static const struct qcom_power_map sm8750_gdscs[] = {
+	[GCC_PCIE_0_GDSC] = {
+		.reg = 0x6b004,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE | VOTABLE,
+	},
+	[GCC_PCIE_0_PHY_GDSC] = {
+		.reg = 0x6c000,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE | VOTABLE,
+	},
+	[GCC_UFS_MEM_PHY_GDSC] = {
+		.reg = 0x9e000,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE,
+	},
+	[GCC_UFS_PHY_GDSC] = {
+		.reg = 0x77004,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE | VOTABLE,
+	},
+	[GCC_USB30_PRIM_GDSC] = {
+		.reg = 0x39004,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE,
+	},
+	[GCC_USB3_PHY_GDSC] = {
+		.reg = 0x50018,
+		.flags = POLL_CFG_GDSCR | RETAIN_FF_ENABLE,
+	},
+};
+
+static struct msm_clk_data sm8750_gcc_data = {
+	.resets = sm8750_gcc_resets,
+	.num_resets = ARRAY_SIZE(sm8750_gcc_resets),
+	.clks = sm8750_clks,
+	.num_clks = ARRAY_SIZE(sm8750_clks),
+	.power_domains = sm8750_gdscs,
+	.num_power_domains = ARRAY_SIZE(sm8750_gdscs),
+
+	.enable = sm8750_enable,
+	.set_rate = sm8750_set_rate,
+};
+
+static const struct udevice_id gcc_sm8750_of_match[] = {
+	{
+		.compatible = "qcom,sm8750-gcc",
+		.data = (ulong)&sm8750_gcc_data,
+	},
+	{ }
+};
+
+U_BOOT_DRIVER(gcc_sm8750) = {
+	.name		= "gcc_sm8750",
+	.id		= UCLASS_NOP,
+	.of_match	= gcc_sm8750_of_match,
+	.bind		= qcom_cc_bind,
+	.flags		= DM_FLAG_PRE_RELOC | DM_FLAG_DEFAULT_PD_CTRL_OFF,
+};
+
+/* TCSRCC */
+
+static const struct gate_clk sm8750_tcsr_clks[] = {
+	GATE_CLK(TCSR_PCIE_0_CLKREF_EN,		0x0000, BIT(0)),
+	GATE_CLK(TCSR_UFS_CLKREF_EN,		0x1000, BIT(0)),
+	GATE_CLK(TCSR_USB2_CLKREF_EN,		0x2000, BIT(0)),
+	GATE_CLK(TCSR_USB3_CLKREF_EN,		0x3000, BIT(0)),
+};
+
+static struct msm_clk_data sm8750_tcsrcc_data = {
+	.clks = sm8750_tcsr_clks,
+	.num_clks = ARRAY_SIZE(sm8750_tcsr_clks),
+};
+
+static int tcsrcc_sm8750_clk_enable(struct clk *clk)
+{
+	struct msm_clk_priv *priv = dev_get_priv(clk->dev);
+
+	return qcom_gate_clk_en(priv, clk->id);
+}
+
+static ulong tcsrcc_sm8750_clk_get_rate(struct clk *clk)
+{
+	return TCXO_RATE;
+}
+
+static int tcsrcc_sm8750_clk_probe(struct udevice *dev)
+{
+	struct msm_clk_data *data = (struct msm_clk_data *)dev_get_driver_data(dev);
+	struct msm_clk_priv *priv = dev_get_priv(dev);
+
+	priv->base = dev_read_addr(dev);
+	if (priv->base == FDT_ADDR_T_NONE)
+		return -EINVAL;
+
+	priv->data = data;
+
+	return 0;
+}
+
+static const struct clk_ops tcsrcc_sm8750_clk_ops = {
+	.enable = tcsrcc_sm8750_clk_enable,
+	.get_rate = tcsrcc_sm8750_clk_get_rate,
+};
+
+static const struct udevice_id tcsrcc_sm8750_of_match[] = {
+	{
+		.compatible = "qcom,sm8750-tcsr",
+		.data = (ulong)&sm8750_tcsrcc_data,
+	},
+	{ }
+};
+
+U_BOOT_DRIVER(tcsrcc_sm8750) = {
+	.name		= "tcsrcc_sm8750",
+	.id		= UCLASS_CLK,
+	.of_match	= tcsrcc_sm8750_of_match,
+	.ops		= &tcsrcc_sm8750_clk_ops,
+	.priv_auto	= sizeof(struct msm_clk_priv),
+	.probe		= tcsrcc_sm8750_clk_probe,
+	.flags		= DM_FLAG_PRE_RELOC | DM_FLAG_DEFAULT_PD_CTRL_OFF,
+};

-- 
2.56.1

