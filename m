From: Sirius Crimson <crimson1984@foxmail.com>
Date: Wed, 30 Dec 2026 20:36:39 +0800
Subject: [PATCH 3/3] scsi: ufs: propagate OPP and clock scaling errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ufs-mcq-qcom-fixes-v1-3-dd133bd72a8e@foxmail.com>
References: <20261230-ufs-mcq-qcom-fixes-v1-0-dd133bd72a8e@foxmail.com>
In-Reply-To: <20261230-ufs-mcq-qcom-fixes-v1-0-dd133bd72a8e@foxmail.com>
To: Alim Akhtar <alim.akhtar@samsung.com>, 
 Bart Van Assche <bvanassche@acm.org>, Bean Huo <beanhuo@micron.com>, 
 Stanley Jhu <stanleyjhu@google.com>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-scsi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, Sirius Crimson <crimson1984@foxmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798634198; l=9956;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=pOvoCPOrO4yfTEdyjOcVEy1Vey90X4TwX++H+wu5ctE=;
 b=ssLeQTJfqFalnYsMqT059LpbXqAu005/ZpYlSx/5skqj2Uy27pP0wEGokjz2D4ATFq6wWtD4s
 GdV4E59n7fpChLHNgdgNvagGrtf0uALCpJqQdF9/C/5KVcc0RhgZ3wG
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Clock-scaling error paths across ufshcd and ufs-qcom drop failures and
can leave the link stuck in Hibern8 with inconsistent timers:

- ufs_qcom_opp_freq_to_clk_freq() returns 0 on lookup errors instead of
  a negative errno, preventing callers from aborting scaling.
- ufshcd_scale_clks() continues without forcing error recovery after a
  partial rate change or after a POST_CHANGE failure (such as a failed
  Hibern8 exit), and assumes hba->devfreq is non-NULL when rolling back
  OPP rates.
- ufshcd_devfreq_scale() ignores signed errors from
  freq_to_gear_speed() and attempts gear rollback even when the host is
  no longer operational.
- ufshcd_host_reset_and_restore() ignores ufshcd_scale_clks() failures,
  and ufs_qcom_clk_scale_notify() drops ufshcd_uic_hibern8_exit()
  errors.

Propagate these errors end to end:

- Return signed long errnos from ufs_qcom_opp_freq_to_clk_freq() and
  handle them in ufs_qcom_cfg_timers(), ufs_qcom_set_core_clk_ctrl(),
  and ufs_qcom_freq_to_gear_speed().
- Change ufs_hba_variant_ops->freq_to_gear_speed() and its sole in-tree
  implementation (ufs-qcom) together to return int for bisectability.
- Force error recovery in ufshcd_scale_clks() when the host is active
  and either rate change or POST_CHANGE fails, and guard hba->devfreq
  during OPP rollback.
- Check UFSHCD_STATE_OPERATIONAL before rolling back gear on failed
  scale-down in ufshcd_devfreq_scale().
- Propagate ufshcd_scale_clks() errors in
  ufshcd_host_reset_and_restore() and ufshcd_uic_hibern8_exit() errors
  in ufs_qcom_clk_scale_notify().

Tested on Xiaomi MIX Flip (SM8650, UFS 4.0 with ICE enabled).

Codex was used to assist with drafting the patch and commit message;
the changes were reviewed and verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
 drivers/ufs/core/ufshcd-priv.h |  2 +-
 drivers/ufs/core/ufshcd.c      | 33 ++++++++++++++++++++++++++-------
 drivers/ufs/host/ufs-qcom.c    | 28 +++++++++++++++++-----------
 include/ufs/ufshcd.h           |  2 +-
 4 files changed, 45 insertions(+), 20 deletions(-)

diff --git a/drivers/ufs/core/ufshcd-priv.h b/drivers/ufs/core/ufshcd-priv.h
index c1f7c5222ea558e5abad122dd73e62106fa8d7dd..dc30d9b915fc7f41dbaa7e1d825b5fbad52d28a6 100644
--- a/drivers/ufs/core/ufshcd-priv.h
+++ b/drivers/ufs/core/ufshcd-priv.h
@@ -308,7 +308,7 @@ static inline int ufshcd_mcq_vops_config_esi(struct ufs_hba *hba)
 	return -EOPNOTSUPP;
 }
 
-static inline u32 ufshcd_vops_freq_to_gear_speed(struct ufs_hba *hba, unsigned long freq)
+static inline int ufshcd_vops_freq_to_gear_speed(struct ufs_hba *hba, unsigned long freq)
 {
 	if (hba->vops && hba->vops->freq_to_gear_speed)
 		return hba->vops->freq_to_gear_speed(hba, freq);
diff --git a/drivers/ufs/core/ufshcd.c b/drivers/ufs/core/ufshcd.c
index 105a8bddbb3de56be38335f1e5f51a9df4659b15..3c25df0e81dbada2fcf22f94b45af43ec7a02798 100644
--- a/drivers/ufs/core/ufshcd.c
+++ b/drivers/ufs/core/ufshcd.c
@@ -1201,16 +1201,29 @@ int ufshcd_scale_clks(struct ufs_hba *hba, unsigned long freq, bool scale_up)
 		ret = ufshcd_opp_set_rate(hba, freq);
 	else
 		ret = ufshcd_set_clk_freq(hba, scale_up);
-	if (ret)
+	if (ret) {
+		/*
+		 * A partial rate change can leave the link in Hibern8 with
+		 * inconsistent timers. Block dispatch before unquiescing.
+		 */
+		if (ufshcd_is_hba_active(hba))
+			ufshcd_force_error_recovery(hba);
 		goto out;
+	}
 
 	ret = ufshcd_vops_clk_scale_notify(hba, scale_up, freq, POST_CHANGE);
 	if (ret) {
-		if (hba->use_pm_opp)
+		if (hba->use_pm_opp && hba->devfreq)
 			ufshcd_opp_set_rate(hba,
 					    hba->devfreq->previous_freq);
-		else
+		else if (!hba->use_pm_opp)
 			ufshcd_set_clk_freq(hba, !scale_up);
+		/*
+		 * POST_CHANGE may fail in ufshcd_uic_hibern8_exit(), leaving
+		 * the link stuck in Hibern8 while operational.
+		 */
+		if (ufshcd_is_hba_active(hba))
+			ufshcd_force_error_recovery(hba);
 		goto out;
 	}
 
@@ -1512,10 +1525,12 @@ static int ufshcd_devfreq_scale(struct ufs_hba *hba, unsigned long freq,
 				bool scale_up)
 {
 	u32 old_gear = hba->pwr_info.gear_rx;
-	u32 new_gear = 0;
+	int new_gear;
 	int ret = 0;
 
 	new_gear = ufshcd_vops_freq_to_gear_speed(hba, freq);
+	if (new_gear < 0)
+		return new_gear;
 
 	ret = ufshcd_clock_scaling_prepare(hba, 1 * USEC_PER_SEC);
 	if (ret)
@@ -1530,7 +1545,7 @@ static int ufshcd_devfreq_scale(struct ufs_hba *hba, unsigned long freq,
 
 	ret = ufshcd_scale_clks(hba, freq, scale_up);
 	if (ret) {
-		if (!scale_up)
+		if (!scale_up && hba->ufshcd_state == UFSHCD_STATE_OPERATIONAL)
 			ufshcd_scale_gear(hba, old_gear, true);
 		goto out_unprepare;
 	}
@@ -8319,8 +8334,11 @@ static int ufshcd_host_reset_and_restore(struct ufs_hba *hba)
 	hba->silence_err_logs = false;
 
 	/* scale up clocks to max frequency before full reinitialization */
-	if (ufshcd_is_clkscaling_supported(hba))
-		ufshcd_scale_clks(hba, ULONG_MAX, true);
+	if (ufshcd_is_clkscaling_supported(hba)) {
+		err = ufshcd_scale_clks(hba, ULONG_MAX, true);
+		if (err)
+			goto out;
+	}
 
 	err = ufshcd_hba_enable(hba);
 
@@ -8334,6 +8352,7 @@ static int ufshcd_host_reset_and_restore(struct ufs_hba *hba)
 		ufshcd_process_probe_result(hba, probe_start, err);
 	}
 
+out:
 	if (err)
 		dev_err(hba->dev, "%s: Host init failed %d\n", __func__, err);
 	ufshcd_update_evt_hist(hba, UFS_EVT_HOST_RESET, (u32)err);
diff --git a/drivers/ufs/host/ufs-qcom.c b/drivers/ufs/host/ufs-qcom.c
index 82db9cc4f35b29f049607dbe7cdeb5a7c9f16e6b..8d02cbf76ab02df63eeced501170930a70e66ffb 100644
--- a/drivers/ufs/host/ufs-qcom.c
+++ b/drivers/ufs/host/ufs-qcom.c
@@ -126,8 +126,8 @@ static const struct {
 };
 
 static void ufs_qcom_get_default_testbus_cfg(struct ufs_qcom_host *host);
-static unsigned long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
-						   unsigned long freq, char *name);
+static long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
+					  unsigned long freq, char *name);
 static int ufs_qcom_set_core_clk_ctrl(struct ufs_hba *hba, bool is_scale_up, unsigned long freq);
 
 static struct ufs_qcom_host *rcdev_to_ufs_host(struct reset_controller_dev *rcd)
@@ -690,7 +690,7 @@ static int ufs_qcom_cfg_timers(struct ufs_hba *hba, bool is_pre_scale_up, unsign
 {
 	struct ufs_qcom_host *host = ufshcd_get_variant(hba);
 	struct ufs_clk_info *clki;
-	unsigned long clk_freq = 0;
+	long clk_freq = 0;
 	u32 core_clk_cycles_per_us;
 
 	/*
@@ -704,6 +704,8 @@ static int ufs_qcom_cfg_timers(struct ufs_hba *hba, bool is_pre_scale_up, unsign
 
 	if (hba->use_pm_opp && freq != ULONG_MAX) {
 		clk_freq = ufs_qcom_opp_freq_to_clk_freq(hba, freq, "core_clk");
+		if (clk_freq < 0)
+			return clk_freq;
 		if (clk_freq)
 			goto cfg_timers;
 	}
@@ -1839,11 +1841,13 @@ static int ufs_qcom_set_core_clk_ctrl(struct ufs_hba *hba, bool is_scale_up, uns
 	struct ufs_clk_info *clki;
 	u32 cycles_in_1us = 0;
 	u32 core_clk_ctrl_reg;
-	unsigned long clk_freq;
+	long clk_freq;
 	int err;
 
 	if (hba->use_pm_opp && freq != ULONG_MAX) {
 		clk_freq = ufs_qcom_opp_freq_to_clk_freq(hba, freq, "core_clk_unipro");
+		if (clk_freq < 0)
+			return clk_freq;
 		if (clk_freq) {
 			cycles_in_1us = ceil(clk_freq, HZ_PER_MHZ);
 			goto set_core_clk_ctrl;
@@ -1993,7 +1997,7 @@ static int ufs_qcom_clk_scale_notify(struct ufs_hba *hba, bool scale_up,
 		}
 
 		ufs_qcom_icc_update_bw(host);
-		ufshcd_uic_hibern8_exit(hba);
+		return ufshcd_uic_hibern8_exit(hba);
 	}
 
 	return 0;
@@ -2501,8 +2505,8 @@ static int ufs_qcom_config_esi(struct ufs_hba *hba)
 	return 0;
 }
 
-static unsigned long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
-						   unsigned long freq, char *name)
+static long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
+					  unsigned long freq, char *name)
 {
 	struct ufs_clk_info *clki;
 	struct dev_pm_opp *opp;
@@ -2513,7 +2517,7 @@ static unsigned long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
 	opp = dev_pm_opp_find_freq_exact_indexed(hba->dev, freq, 0, true);
 	if (IS_ERR(opp)) {
 		dev_err(hba->dev, "Failed to find OPP for exact frequency %lu\n", freq);
-		return 0;
+		return PTR_ERR(opp);
 	}
 
 	list_for_each_entry(clki, &hba->clk_list_head, list) {
@@ -2528,7 +2532,7 @@ static unsigned long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
 	if (!found) {
 		dev_err(hba->dev, "Failed to find clock '%s' in clk list\n", name);
 		dev_pm_opp_put(opp);
-		return 0;
+		return -ENOENT;
 	}
 
 	clk_freq = dev_pm_opp_get_freq_indexed(opp, idx);
@@ -2538,15 +2542,17 @@ static unsigned long ufs_qcom_opp_freq_to_clk_freq(struct ufs_hba *hba,
 	return clk_freq;
 }
 
-static u32 ufs_qcom_freq_to_gear_speed(struct ufs_hba *hba, unsigned long freq)
+static int ufs_qcom_freq_to_gear_speed(struct ufs_hba *hba, unsigned long freq)
 {
 	u32 gear = UFS_HS_DONT_CHANGE;
-	unsigned long unipro_freq;
+	long unipro_freq;
 
 	if (!hba->use_pm_opp)
 		return gear;
 
 	unipro_freq = ufs_qcom_opp_freq_to_clk_freq(hba, freq, "core_clk_unipro");
+	if (unipro_freq < 0)
+		return unipro_freq;
 	switch (unipro_freq) {
 	case 403000000:
 		gear = UFS_HS_G5;
diff --git a/include/ufs/ufshcd.h b/include/ufs/ufshcd.h
index 95b6a82601e7bf57ce93c93a7d22d6f242b063eb..6e5fe25c4601d7ec78acf041944e49b7b7d03349 100644
--- a/include/ufs/ufshcd.h
+++ b/include/ufs/ufshcd.h
@@ -471,7 +471,7 @@ struct ufs_hba_variant_ops {
 				       unsigned long *ocqs);
 	int	(*config_esi)(struct ufs_hba *hba);
 	void	(*config_scsi_dev)(struct scsi_device *sdev);
-	u32	(*freq_to_gear_speed)(struct ufs_hba *hba, unsigned long freq);
+	int	(*freq_to_gear_speed)(struct ufs_hba *hba, unsigned long freq);
 	int	(*get_rx_fom)(struct ufs_hba *hba,
 			      struct ufs_pa_layer_attr *pwr_mode,
 			      struct tx_eqtr_iter *h_iter,

-- 
2.47.3

