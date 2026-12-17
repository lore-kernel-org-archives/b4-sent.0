From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 14:02:37 +0100
Subject: [PATCH v2 2/8] clk: qcom: skip halt check for hardware-gated
 branches
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-qcom-sm8750-support-v2-2-c3270d36bfa4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=2835;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=p9Gdi1/Qu6uKhs9m12UmBSahTastaq3w1tWF/frce/8=;
 b=GOjJGjmrPCrEe+Bupb/C3Wld8Z3kZ8liwe74Pk8R1mGO64AN88XkCtiOcsydXVZrX14y+6/9P
 TGdAgrWZxI5Dy7omeoIDxHDaeI0U3QBvho/HmAcaZuPsF/nZQ/GOq5K
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When hardware clock gating (HWCG) is enabled, an idle branch can report
CLK_OFF even though its enable bit is set, so the poll in
qcom_gate_clk_en() times out. Linux ignores the halt status in this
case (clk_branch_wait() in clk-branch.c).

Add an optional hwcg_mask to struct gate_clk and stop polling when that
bit is set in the branch control register. Add GATE_CLK_POLLED_HWCG() to
provide the mask, and build the existing macros from a common name
helper. Existing users are unaffected since their mask is zero.

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Changes in v2:
- New patch to handle hardware gating when polling a clock branch.
  Polling GCC_UFS_PHY_AHB_CLK on the OnePlus Pad 3 exposed a timeout
  that prevented UFS from probing.
---
 drivers/clk/qcom/clock-qcom.c |  3 +++
 drivers/clk/qcom/clock-qcom.h | 14 ++++++++++----
 2 files changed, 13 insertions(+), 4 deletions(-)

diff --git a/drivers/clk/qcom/clock-qcom.c b/drivers/clk/qcom/clock-qcom.c
index 0383c313..250dcc02 100644
--- a/drivers/clk/qcom/clock-qcom.c
+++ b/drivers/clk/qcom/clock-qcom.c
@@ -89,6 +89,9 @@ int qcom_gate_clk_en(const struct msm_clk_priv *priv, unsigned long id)
 
 		for (count = 0; count < 200; count++) {
 			val = readl(priv->base + priv->data->clks[id].cbcr_reg);
+			/* A hardware-gated branch may stay halted while idle. */
+			if (val & priv->data->clks[id].hwcg_mask)
+				break;
 			val &= BRANCH_CHECK_MASK;
 			if (val == BRANCH_ON_VAL || val == BRANCH_NOC_FSM_ON_VAL)
 				break;
diff --git a/drivers/clk/qcom/clock-qcom.h b/drivers/clk/qcom/clock-qcom.h
index 32ecda3f..509a8efb 100644
--- a/drivers/clk/qcom/clock-qcom.h
+++ b/drivers/clk/qcom/clock-qcom.h
@@ -55,6 +55,7 @@ struct freq_tbl {
 struct gate_clk {
 	uintptr_t reg;
 	u32 en_val;
+	u32 hwcg_mask;
 	uintptr_t cbcr_reg;
 	const char *name;
 };
@@ -64,13 +65,18 @@ struct gate_clk {
  * is running before we start making use of devices or registers.
  */
 #ifdef DEBUG
-#define GATE_CLK(clk, reg, val) [clk] = { reg, val, 0, #clk }
-#define GATE_CLK_POLLED(clk, en_reg, val, cbcr_reg) [clk] = { en_reg, val, cbcr_reg, #clk }
+#define GATE_CLK_NAME(name) name
 #else
-#define GATE_CLK(clk, reg, val) [clk] = { reg, val, 0, NULL }
-#define GATE_CLK_POLLED(clk, en_reg, val, cbcr_reg) [clk] = { en_reg, val, cbcr_reg, NULL }
+#define GATE_CLK_NAME(...) NULL
 #endif
 
+#define GATE_CLK(clk, reg, val) \
+	[clk] = { reg, val, 0, 0, GATE_CLK_NAME(#clk) }
+#define GATE_CLK_POLLED(clk, en_reg, val, cbcr_reg) \
+	[clk] = { en_reg, val, 0, cbcr_reg, GATE_CLK_NAME(#clk) }
+#define GATE_CLK_POLLED_HWCG(clk, en_reg, val, cbcr_reg, mask) \
+	[clk] = { en_reg, val, mask, cbcr_reg, GATE_CLK_NAME(#clk) }
+
 struct qcom_reset_map {
 	unsigned int reg;
 	u8 bit;

-- 
2.56.1

