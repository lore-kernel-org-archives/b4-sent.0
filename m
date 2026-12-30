From: Sirius Crimson <crimson1984@foxmail.com>
Date: Wed, 30 Dec 2026 20:30:53 +0800
Subject: [PATCH] soc: qcom: ice: unwind clocks and propagate self-test
 failures
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-qcom-ice-resume-fixes-v1-1-b0fc39959c10@foxmail.com>
X-B4-Tracking: v=1; b=H4sIAHz5NGsC/x3LSwqEMBBF0a1IjS3Q9E/cijgI5Ut3DeInhSIE9
 97B4eFyMxmSwqivMiUcarrMBW1dkfz8/AXrVEyuce/WPRreZImsAk6wPYKDnjCGFwm+ez0/wVN
 514Q7lHUYr+sPNsIV12cAAAA=
X-Change-ID: 20261230-qcom-ice-resume-fixes-eaccfa8547fa
To: Abel Vesa <abelvesa@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-crypto@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sirius Crimson <crimson1984@foxmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798633863; l=4519;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=+qwg/4CDufbx1U/gUmvJPc+DjKrYwbcy5kCS36iuNts=;
 b=wpOE/bufMnzxxcCOsIS2Mp0Yzjb/847k1eQ0GHrjucru0U15KWgtt5iIuFcb/JsjOFH+GPoLm
 C/e27cTmhhlAwjql11d/1xY8FY38Kj+otykVmdtiB5XOvHruurB9JvS
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qcom_ice_wait_bist_status() and qcom_ice_resume() currently leave ICE
clocks enabled, keep hwkm_init_complete set, and report success when
clock enabling or HWKM built-in self-test (BIST) fails:

- Clear ice->hwkm_init_complete at the start of qcom_ice_hwkm_init()
  and on any error in qcom_ice_wait_bist_status(), setting it to true
  only after BIST polling and HWKM status checks succeed. This avoids
  leaving HWKM marked ready on a BIST timeout or status mismatch in
  both qcom_ice_enable() and qcom_ice_resume().
- Return -EIO from qcom_ice_wait_bist_status() when HWKM status bits
  do not match instead of silently returning 0, so callers observe the
  failure and cannot treat an uninitialized HWKM as ready. Update the
  stale comments to match this behavior.
- In qcom_ice_resume(), disable and unprepare ice->core_clk when
  enabling ice->iface_clk fails instead of leaking the core clock.
- In qcom_ice_resume(), call qcom_ice_suspend(ice) if
  qcom_ice_wait_bist_status() fails so both clocks are unwound.

Codex was used to assist with drafting the patch and commit message;
the changes were reviewed and verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
 drivers/soc/qcom/ice.c | 31 ++++++++++++++++++-------------
 1 file changed, 18 insertions(+), 13 deletions(-)

diff --git a/drivers/soc/qcom/ice.c b/drivers/soc/qcom/ice.c
index e256595b9826f3effa0ec7e85980d01d10079a20..ca41e444885c241a5bbb0a28d74633865dcc7e70 100644
--- a/drivers/soc/qcom/ice.c
+++ b/drivers/soc/qcom/ice.c
@@ -219,13 +219,10 @@ static void qcom_ice_optimization_enable(struct qcom_ice *ice)
  * Wait until the ICE BIST (built-in self-test) has completed.
  *
  * This may be necessary before ICE can be used.
- * Note that we don't really care whether the BIST passed or failed;
- * we really just want to make sure that it isn't still running. This is
- * because (a) the BIST is a FIPS compliance thing that never fails in
- * practice, (b) ICE is documented to reject crypto requests if the BIST
- * fails, so we needn't do it in software too, and (c) properly testing
- * storage encryption requires testing the full storage stack anyway,
- * and not relying on hardware-level self-tests.
+ * In legacy mode we only need to wait until the BIST is no longer running.
+ * In HWKM mode, also verify the HWKM BIST and boot status bits and leave
+ * hwkm_init_complete cleared on any timeout or status mismatch so wrapped
+ * key programming cannot proceed on an uninitialized HWKM.
  */
 static int qcom_ice_wait_bist_status(struct qcom_ice *ice)
 {
@@ -237,6 +234,7 @@ static int qcom_ice_wait_bist_status(struct qcom_ice *ice)
 				 50, 5000);
 	if (err) {
 		dev_err(ice->dev, "Timed out waiting for ICE self-test to complete\n");
+		ice->hwkm_init_complete = false;
 		return err;
 	}
 
@@ -248,11 +246,13 @@ static int qcom_ice_wait_bist_status(struct qcom_ice *ice)
 	     QCOM_ICE_HWKM_CRYPTO_BIST_DONE(ice->hwkm_version) |
 	     QCOM_ICE_HWKM_BIST_DONE(ice->hwkm_version))) {
 		dev_err(ice->dev, "HWKM self-test error!\n");
-		/*
-		 * Too late to revoke use_hwkm here, as it was already
-		 * propagated up the stack into the crypto capabilities.
-		 */
+		ice->hwkm_init_complete = false;
+		return -EIO;
 	}
+
+	if (ice->use_hwkm)
+		ice->hwkm_init_complete = true;
+
 	return 0;
 }
 
@@ -260,6 +260,7 @@ static void qcom_ice_hwkm_init(struct qcom_ice *ice)
 {
 	u32 regval;
 
+	ice->hwkm_init_complete = false;
 	if (!ice->use_hwkm)
 		return;
 
@@ -298,7 +299,6 @@ static void qcom_ice_hwkm_init(struct qcom_ice *ice)
 	/* Clear the HWKM response FIFO. */
 	qcom_ice_writel(ice, QCOM_ICE_HWKM_RSP_FIFO_CLEAR_VAL,
 			QCOM_ICE_REG_HWKM_BANK0_BANKN_IRQ_STATUS);
-	ice->hwkm_init_complete = true;
 }
 
 int qcom_ice_enable(struct qcom_ice *ice)
@@ -324,10 +324,15 @@ int qcom_ice_resume(struct qcom_ice *ice)
 	err = clk_prepare_enable(ice->iface_clk);
 	if (err) {
 		dev_err(dev, "Failed to enable iface clock: %d\n", err);
+		clk_disable_unprepare(ice->core_clk);
 		return err;
 	}
 	qcom_ice_hwkm_init(ice);
-	return qcom_ice_wait_bist_status(ice);
+	err = qcom_ice_wait_bist_status(ice);
+	if (err)
+		qcom_ice_suspend(ice);
+
+	return err;
 }
 EXPORT_SYMBOL_GPL(qcom_ice_resume);
 

---
base-commit: fe13a9e3e62e03e2d6daa2754c77a6377b1b12da
change-id: 20261230-qcom-ice-resume-fixes-eaccfa8547fa

Best regards,
-- 
Sirius Crimson <crimson1984@foxmail.com>

