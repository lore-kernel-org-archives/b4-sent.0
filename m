From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Tue, 22 Dec 2026 21:53:35 +0100
Subject: [PATCH] clk: qcom: branch: only report branches as enabled when
 they are running
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-clk_qcom_branch_enabled_only-v1-1-8e2870bd5ba1@oldschoolsolutions.biz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MUQqDMAwA0KtIvleoQRx6lTFKm2Ya7NKtBdkQ7
 76yz/fzDqhchCvM3QGFd6mStaG/dECr14WNxGZAi2OPiIbS5t6Uny4Ur7Q6Vh8SR5c1fc3AYbo
 OEcnaEVrxKvyQz7+/3c/zB/g9IARuAAAA
X-Change-ID: 20261222-clk_qcom_branch_enabled_only-4eb974d2c006
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 Ethan RAMSEY <132889564+3thanRam@users.noreply.github.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797972827; l=5119;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=Y67vLLRNvB5jxooyDyelp4K+OxqiIGCdaGqivgTQu9c=;
 b=qwOsGumSh9n7j6YO/SidRBLGSEOghlls+CB02EsoqJmvOwt0n5hw/avj8lxmPXfpQO+ZsGGCY
 DZknKdRnuy6DTyj9aqXQuhtIHYyA8zbD/dSglM5IWmyhBFiF7SE/5Yl
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_branch2_ops and its variants implement .is_enabled (and
.is_prepared) with clk_is_enabled_regmap(), which only reads the CBCR
enable bit.  Firmware can leave that bit set on a branch that has
stopped since, e.g. because the PHY sourcing the clock was reset before
handover.  The clock core then treats the branch as enabled in
clk_disable_unused(), clk_summary and clk_hw_is_enabled() /
__clk_is_enabled(), although CLK_OFF in the same register says that it
is halted.

This was seen on a Dell Latitude 5455 (X1P), where the UEFI leaves the
enable bits of disp_cc_mdss_dptx3_link_clk and
disp_cc_mdss_dptx3_pixel0_clk set while CLK_OFF reads 1.  A consumer
that uses __clk_is_enabled() to find the clocks left running by the
bootloader, and then takes them over, ends up calling clk_enable() on a
halted branch, and the halt check of the enable path times out:

  disp_cc_mdss_dptx3_link_clk status stuck at 'off'
  WARNING: ... clk_branch_toggle

Add clk_branch2_is_enabled(), which additionally requires the branch
status to report "on", using the same check that clk_branch2_enable()
waits for. The status is only consulted for BRANCH_HALT and
BRANCH_HALT_ENABLE branches that are not in hardware clock gating mode.
Voted branches (the enable bit is this master's vote, the status the
aggregate of all voters), branches without a usable status bit
(BRANCH_HALT_DELAY, BRANCH_HALT_SKIP) and branches under hardware clock
gating keep reporting the plain enable bit.

Use the helper for .is_enabled of clk_branch2_ops, clk_branch2_aon_ops
and clk_branch2_mem_ops, and for .is_prepared of
clk_branch2_prepare_ops. clk_branch_ops and clk_branch_simple_ops are
left alone.

As a consequence, clk_disable_unused() no longer clears a stale enable
bit on a branch that is halted when it runs.

Tested on a Lenovo IdeaCentre Mini 01Q8X10 (X1P42100) and a Lenovo
ThinkPad T14s (X1E78100).

Reported-by: Ethan RAMSEY <132889564+3thanRam@users.noreply.github.com>
Link: https://github.com/jglathe/linux_ms_dev_kit/issues/105
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/clk/qcom/clk-branch.c | 38 ++++++++++++++++++++++++++++++++++----
 1 file changed, 34 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/qcom/clk-branch.c b/drivers/clk/qcom/clk-branch.c
index 444e7d8648d42..68c7f31e7fd6f 100644
--- a/drivers/clk/qcom/clk-branch.c
+++ b/drivers/clk/qcom/clk-branch.c
@@ -59,6 +59,36 @@ static bool clk_branch2_check_halt(const struct clk_branch *br, bool enabling)
 	return (val & CBCR_CLK_OFF) == (invert ? 0 : CBCR_CLK_OFF);
 }
 
+/*
+ * The enable bit only says that a clock was requested. Firmware may leave it
+ * set on a branch that has stopped since, e.g. because its PHY source was
+ * powered down. Report such a branch as disabled, so that "enabled" means
+ * the clock is actually running.
+ *
+ * The status bit is only consulted when it describes this branch alone and
+ * is checked on enable anyway: not for voted branches, where the enable bit
+ * is our vote and the status is the aggregate of all voters; not for
+ * branches without a usable status bit (BRANCH_HALT_DELAY, BRANCH_HALT_SKIP);
+ * and not under hardware clock gating, which may halt the branch at any time.
+ */
+static int clk_branch2_is_enabled(struct clk_hw *hw)
+{
+	struct clk_branch *br = to_clk_branch(hw);
+	int ret;
+
+	ret = clk_is_enabled_regmap(hw);
+	if (ret <= 0)
+		return ret;
+
+	if (br->halt_check != BRANCH_HALT && br->halt_check != BRANCH_HALT_ENABLE)
+		return 1;
+
+	if (clk_branch_in_hwcg_mode(br))
+		return 1;
+
+	return clk_branch2_check_halt(br, true);
+}
+
 static int clk_branch_wait(const struct clk_branch *br, bool enabling,
 		bool (check_halt)(const struct clk_branch *, bool))
 {
@@ -168,20 +198,20 @@ static void clk_branch2_mem_disable(struct clk_hw *hw)
 const struct clk_ops clk_branch2_mem_ops = {
 	.enable = clk_branch2_mem_enable,
 	.disable = clk_branch2_mem_disable,
-	.is_enabled = clk_is_enabled_regmap,
+	.is_enabled = clk_branch2_is_enabled,
 };
 EXPORT_SYMBOL_GPL(clk_branch2_mem_ops);
 
 const struct clk_ops clk_branch2_ops = {
 	.enable = clk_branch2_enable,
 	.disable = clk_branch2_disable,
-	.is_enabled = clk_is_enabled_regmap,
+	.is_enabled = clk_branch2_is_enabled,
 };
 EXPORT_SYMBOL_GPL(clk_branch2_ops);
 
 const struct clk_ops clk_branch2_aon_ops = {
 	.enable = clk_branch2_enable,
-	.is_enabled = clk_is_enabled_regmap,
+	.is_enabled = clk_branch2_is_enabled,
 };
 EXPORT_SYMBOL_GPL(clk_branch2_aon_ops);
 
@@ -195,6 +225,6 @@ EXPORT_SYMBOL_GPL(clk_branch_simple_ops);
 const struct clk_ops clk_branch2_prepare_ops = {
 	.prepare = clk_branch2_enable,
 	.unprepare = clk_branch2_disable,
-	.is_prepared = clk_is_enabled_regmap,
+	.is_prepared = clk_branch2_is_enabled,
 };
 EXPORT_SYMBOL_GPL(clk_branch2_prepare_ops);

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261222-clk_qcom_branch_enabled_only-4eb974d2c006

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

