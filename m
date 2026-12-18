From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 12:35:36 +0000
Subject: [PATCH v3] PCI: dwc: Do not treat all-ones read as enabled iATU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-pci-dwc-iatu-all-ones-v3-1-25fb839144da@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0Jm7Rg6RoiuvAdhMXQKTAKUtIgaw
 t2tXMDle8l/f4PogroI92yD4FaN6qcEl1MGtuepc6iSGCinwpApcbaK8rKovDyRhwH95CLe2HJ
 ZNGKoJUjbObhW30e3qhP3GhcfPsfNSj/7r7gSGmQxrb1KYySXRzeyDmfrR6j3ff8Cx6BwlroAA
 AA=
X-Change-ID: 20261217-pci-dwc-iatu-all-ones-9aca76bd12f2
To: jingoohan1@gmail.com, lpieralisi@kernel.org, kwilczynski@kernel.org, 
 bhelgaas@google.com, mani@kernel.org
Cc: linux-kernel@vger.kernel.org, krishna.chundru@oss.qualcomm.com, 
 robh@kernel.org, rathodpriyank@google.com, linux-pci@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797597335; l=6916;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=ITPHLMyzybl3+UR9xa+XBNNskDAi+g550DiZt2Xbt+4=;
 b=36rdevaH4bYIXA5LYS3tUBrvvH8vZ5hqn7VB6U4X4mVKEudIp+UIXivfVKFV5LgqAR6cLWaE0
 Nfit8p55racCj3BUO2p+fjXtw/xCsodQ/WMU6JB6d6nNH4Q91QLeZhU
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw_pcie_prog_outbound_atu(), dw_pcie_prog_inbound_atu(), and
dw_pcie_prog_ep_inbound_atu() all poll ATU_REGION_CTRL2 and return success
as soon as (val & ATU_ENABLE) is non-zero.

If the DBI or iATU register space is inaccessible (for example when the
controller clock/power is gated or an aborted read returns 0xffffffff),
U32_MAX has BIT(31) set, so (val & ATU_ENABLE) evaluates to true and
callers proceed with accesses through an unconfigured ATU. Without this
check, downstream config accesses may not fail immediately and instead
stall until a controller completion timeout occurs (microseconds to
milliseconds depending on the controller).

Factor out a shared dw_pcie_wait_atu_enable() helper for the outbound and
inbound polling loops, detect an all-ones readback, and fail with -EIO
using ratelimited error logging so callers such as
dw_pcie_other_conf_map_bus() do not flood the log on repeated config
cycles.

Fixes: e9be4d78618a ("PCI: dwc: designware: Test PCIE_ATU_ENABLE bit specifically")
Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
Reviewed-by: Priyank Rathod <rathodpriyank@google.com>
---
Changes in v3:
- Clarify in the commit message that unconfigured ATU config accesses
  stall until the controller completion timeout (us to ms).
- Keep dev_err_ratelimited(): some DWC glue drivers (e.g. pci-exynos)
  implement link_up() via vendor ELBI registers rather than DBI, and as
  dw_pcie_other_conf_map_bus() notes, the dw_pcie_link_up() check is
  racy by definition. Since an all-ones readback returns -EIO
  immediately without the 45 ms retry delay, ratelimiting avoids log
  floods on repeated accesses while behaving identically on a single error.
- Add Reviewed-by from Priyank Rathod (code unchanged from v2).
- Link to v2: https://lore.kernel.org/r/20261217-pci-dwc-iatu-all-ones-v2-1-ad1fc5db1d0d@gmail.com

Changes in v2:
- Factor out a shared dw_pcie_wait_atu_enable() helper to cover
  dw_pcie_prog_inbound_atu() and dw_pcie_prog_ep_inbound_atu() as well.
- Use dev_err_ratelimited() for the all-ones readback error.
- Add Fixes: tag.
- Link to v1: https://lore.kernel.org/r/CANiBRxftkXbQUJaWbf2FA17rcFCAGX46ckiPqp_HKoNh+=wKBg@mail.gmail.com
---
 drivers/pci/controller/dwc/pcie-designware.c | 84 ++++++++++++----------------
 1 file changed, 35 insertions(+), 49 deletions(-)

diff --git a/drivers/pci/controller/dwc/pcie-designware.c b/drivers/pci/controller/dwc/pcie-designware.c
index 12f102f..5735723 100644
--- a/drivers/pci/controller/dwc/pcie-designware.c
+++ b/drivers/pci/controller/dwc/pcie-designware.c
@@ -15,6 +15,7 @@
 #include <linux/dma/edma.h>
 #include <linux/gpio/consumer.h>
 #include <linux/ioport.h>
+#include <linux/limits.h>
 #include <linux/of.h>
 #include <linux/of_address.h>
 #include <linux/pcie-dwc.h>
@@ -530,12 +531,41 @@ static inline u32 dw_pcie_enable_ecrc(u32 val)
 	return val | ATU_TD;
 }
 
+static int dw_pcie_wait_atu_enable(struct dw_pcie *pci, u32 dir, int index)
+{
+	bool is_ob = dir == ATU_REGION_DIR_OB;
+	u32 retries, val;
+
+	/*
+	 * Make sure ATU enable takes effect before any subsequent config
+	 * and I/O accesses.
+	 */
+	for (retries = 0; retries < LINK_WAIT_MAX_IATU_RETRIES; retries++) {
+		val = dw_pcie_readl_atu(pci, dir, index, ATU_REGION_CTRL2);
+		if (val == U32_MAX) {
+			dev_err_ratelimited(pci->dev,
+					    "Failed to read %s iATU control\n",
+					    is_ob ? "outbound" : "inbound");
+			return -EIO;
+		}
+		if (val & ATU_ENABLE)
+			return 0;
+
+		mdelay(LINK_WAIT_IATU);
+	}
+
+	dev_err(pci->dev, "%s iATU is not being enabled\n",
+		is_ob ? "Outbound" : "Inbound");
+
+	return -ETIMEDOUT;
+}
+
 int dw_pcie_prog_outbound_atu(struct dw_pcie *pci,
 			      const struct dw_pcie_ob_atu_cfg *atu)
 {
 	u64 parent_bus_addr = atu->parent_bus_addr;
-	u32 retries, val;
 	u64 limit_addr;
+	u32 val;
 
 	if (atu->index >= pci->num_ob_windows)
 		return -ENOSPC;
@@ -581,21 +611,7 @@ int dw_pcie_prog_outbound_atu(struct dw_pcie *pci,
 		val |= ATU_DMA_BYPASS;
 	dw_pcie_writel_atu_ob(pci, atu->index, ATU_REGION_CTRL2, val);
 
-	/*
-	 * Make sure ATU enable takes effect before any subsequent config
-	 * and I/O accesses.
-	 */
-	for (retries = 0; retries < LINK_WAIT_MAX_IATU_RETRIES; retries++) {
-		val = dw_pcie_readl_atu_ob(pci, atu->index, ATU_REGION_CTRL2);
-		if (val & ATU_ENABLE)
-			return 0;
-
-		mdelay(LINK_WAIT_IATU);
-	}
-
-	dev_err(pci->dev, "Outbound iATU is not being enabled\n");
-
-	return -ETIMEDOUT;
+	return dw_pcie_wait_atu_enable(pci, ATU_REGION_DIR_OB, atu->index);
 }
 
 static inline u32 dw_pcie_readl_atu_ib(struct dw_pcie *pci, u32 index, u32 reg)
@@ -613,7 +629,7 @@ int dw_pcie_prog_inbound_atu(struct dw_pcie *pci, int index, int type,
 			     u64 parent_bus_addr, u64 pci_addr, u64 size)
 {
 	u64 limit_addr = pci_addr + size - 1;
-	u32 retries, val;
+	u32 val;
 
 	if (index >= pci->num_ib_windows)
 		return -ENOSPC;
@@ -647,28 +663,12 @@ int dw_pcie_prog_inbound_atu(struct dw_pcie *pci, int index, int type,
 	dw_pcie_writel_atu_ib(pci, index, ATU_REGION_CTRL1, val);
 	dw_pcie_writel_atu_ib(pci, index, ATU_REGION_CTRL2, ATU_ENABLE);
 
-	/*
-	 * Make sure ATU enable takes effect before any subsequent config
-	 * and I/O accesses.
-	 */
-	for (retries = 0; retries < LINK_WAIT_MAX_IATU_RETRIES; retries++) {
-		val = dw_pcie_readl_atu_ib(pci, index, ATU_REGION_CTRL2);
-		if (val & ATU_ENABLE)
-			return 0;
-
-		mdelay(LINK_WAIT_IATU);
-	}
-
-	dev_err(pci->dev, "Inbound iATU is not being enabled\n");
-
-	return -ETIMEDOUT;
+	return dw_pcie_wait_atu_enable(pci, ATU_REGION_DIR_IB, index);
 }
 
 int dw_pcie_prog_ep_inbound_atu(struct dw_pcie *pci, u8 func_no, int index,
 				int type, u64 parent_bus_addr, u8 bar, size_t size)
 {
-	u32 retries, val;
-
 	if (!IS_ALIGNED(parent_bus_addr, pci->region_align) ||
 	    !IS_ALIGNED(parent_bus_addr, size))
 		return -EINVAL;
@@ -684,21 +684,7 @@ int dw_pcie_prog_ep_inbound_atu(struct dw_pcie *pci, u8 func_no, int index,
 			      ATU_ENABLE | ATU_FUNC_NUM_MATCH_EN |
 			      ATU_BAR_MODE_ENABLE | (bar << 8));
 
-	/*
-	 * Make sure ATU enable takes effect before any subsequent config
-	 * and I/O accesses.
-	 */
-	for (retries = 0; retries < LINK_WAIT_MAX_IATU_RETRIES; retries++) {
-		val = dw_pcie_readl_atu_ib(pci, index, ATU_REGION_CTRL2);
-		if (val & ATU_ENABLE)
-			return 0;
-
-		mdelay(LINK_WAIT_IATU);
-	}
-
-	dev_err(pci->dev, "Inbound iATU is not being enabled\n");
-
-	return -ETIMEDOUT;
+	return dw_pcie_wait_atu_enable(pci, ATU_REGION_DIR_IB, index);
 }
 
 void dw_pcie_disable_atu(struct dw_pcie *pci, u32 dir, int index)

---
base-commit: 63d15e87560da6705417879843fda784582891ab
change-id: 20261217-pci-dwc-iatu-all-ones-9aca76bd12f2

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

