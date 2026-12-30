From: Sirius Crimson <crimson1984@foxmail.com>
Date: Wed, 30 Dec 2026 20:36:38 +0800
Subject: [PATCH 2/3] scsi: ufs: propagate HCE, ICE, and Hibern8 enable
 errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ufs-mcq-qcom-fixes-v1-2-dd133bd72a8e@foxmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798634198; l=5296;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=UxXXWNJ0ok7fKl99zZo0KMz1ZuXC3QZqFggiVdB3qGU=;
 b=4krJWoJsCNcpteU4WQJBqWLmgtbUsWigLJOEbsZI62gOZzp+QQVJtdAK6Rd96r8luLPWfK3fV
 0F7VcN23lwXCHFCX2UNEd1/4UWxaJ44wjHspgJskLRujkyEfmu7L+Fl
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Host-controller enable and inline crypto engine (ICE) setup paths drop
failures and leave the controller or ICE in an inconsistent state:

- ufshcd_hba_execute_hce() and ufshcd_hba_enable() discard errors from
  ufshcd_vops_hce_enable_notify() on both PRE_CHANGE and POST_CHANGE.
- ufs_qcom_ice_enable() drops qcom_ice_enable() return values, and
  ufs_qcom_hce_enable_notify() and
  ufs_qcom_fw_managed_hce_enable_notify() ignore the ICE enable and
  Hibern8 check results.
- ufs_qcom_check_hibern8() returns the raw positive TX_FSM_STATE value
  instead of a negative errno when the link fails to reach Hibern8.

Propagate these errors end to end and return -ETIMEDOUT from
ufs_qcom_check_hibern8() when TX_FSM_STATE is not TX_FSM_HIBERN8.

Tested on Xiaomi MIX Flip (SM8650, UFS 4.0 with ICE enabled).

Codex was used to assist with drafting the patch and commit message;
the changes were reviewed and verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
 drivers/ufs/core/ufshcd.c   | 16 +++++++++-------
 drivers/ufs/host/ufs-qcom.c | 24 +++++++++++++++---------
 2 files changed, 24 insertions(+), 16 deletions(-)

diff --git a/drivers/ufs/core/ufshcd.c b/drivers/ufs/core/ufshcd.c
index 08cbba9aac97a223b6e378de23994f689979be82..105a8bddbb3de56be38335f1e5f51a9df4659b15 100644
--- a/drivers/ufs/core/ufshcd.c
+++ b/drivers/ufs/core/ufshcd.c
@@ -5218,7 +5218,7 @@ EXPORT_SYMBOL_GPL(ufshcd_hba_stop);
  */
 static int ufshcd_hba_execute_hce(struct ufs_hba *hba)
 {
-	int retry;
+	int retry, ret;
 
 	for (retry = 3; retry > 0; retry--) {
 		if (ufshcd_is_hba_active(hba))
@@ -5228,7 +5228,9 @@ static int ufshcd_hba_execute_hce(struct ufs_hba *hba)
 		/* UniPro link is disabled at this point */
 		ufshcd_set_link_off(hba);
 
-		ufshcd_vops_hce_enable_notify(hba, PRE_CHANGE);
+		ret = ufshcd_vops_hce_enable_notify(hba, PRE_CHANGE);
+		if (ret)
+			return ret;
 
 		/* start controller initialization sequence */
 		ufshcd_hba_start(hba);
@@ -5259,9 +5261,7 @@ static int ufshcd_hba_execute_hce(struct ufs_hba *hba)
 	/* enable UIC related interrupts */
 	ufshcd_enable_intr(hba, UFSHCD_UIC_MASK);
 
-	ufshcd_vops_hce_enable_notify(hba, POST_CHANGE);
-
-	return 0;
+	return ufshcd_vops_hce_enable_notify(hba, POST_CHANGE);
 }
 
 int ufshcd_hba_enable(struct ufs_hba *hba)
@@ -5270,7 +5270,9 @@ int ufshcd_hba_enable(struct ufs_hba *hba)
 
 	if (hba->quirks & UFSHCI_QUIRK_BROKEN_HCE) {
 		ufshcd_set_link_off(hba);
-		ufshcd_vops_hce_enable_notify(hba, PRE_CHANGE);
+		ret = ufshcd_vops_hce_enable_notify(hba, PRE_CHANGE);
+		if (ret)
+			return ret;
 
 		/* enable UIC related interrupts */
 		ufshcd_enable_intr(hba, UFSHCD_UIC_MASK);
@@ -5286,7 +5288,7 @@ int ufshcd_hba_enable(struct ufs_hba *hba)
 			return ret;
 		}
 
-		ufshcd_vops_hce_enable_notify(hba, POST_CHANGE);
+		ret = ufshcd_vops_hce_enable_notify(hba, POST_CHANGE);
 	} else {
 		ret = ufshcd_hba_execute_hce(hba);
 	}
diff --git a/drivers/ufs/host/ufs-qcom.c b/drivers/ufs/host/ufs-qcom.c
index 47fc785612adac7dfa72678654deb4e7dff0f2bd..82db9cc4f35b29f049607dbe7cdeb5a7c9f16e6b 100644
--- a/drivers/ufs/host/ufs-qcom.c
+++ b/drivers/ufs/host/ufs-qcom.c
@@ -157,10 +157,12 @@ static void ufs_qcom_config_ice_allocator(struct ufs_qcom_host *host)
 	ufshcd_writel(hba, config, REG_UFS_MEM_ICE_NUM_CORE);
 }
 
-static inline void ufs_qcom_ice_enable(struct ufs_qcom_host *host)
+static inline int ufs_qcom_ice_enable(struct ufs_qcom_host *host)
 {
 	if (host->hba->caps & UFSHCD_CAP_CRYPTO)
-		qcom_ice_enable(host->ice);
+		return qcom_ice_enable(host->ice);
+
+	return 0;
 }
 
 static const struct blk_crypto_ll_ops ufs_qcom_crypto_ops; /* forward decl */
@@ -317,8 +319,9 @@ static const struct blk_crypto_ll_ops ufs_qcom_crypto_ops = {
 
 #else
 
-static inline void ufs_qcom_ice_enable(struct ufs_qcom_host *host)
+static inline int ufs_qcom_ice_enable(struct ufs_qcom_host *host)
 {
+	return 0;
 }
 
 static int ufs_qcom_ice_init(struct ufs_qcom_host *host)
@@ -445,9 +448,9 @@ static int ufs_qcom_check_hibern8(struct ufs_hba *hba)
 		dev_err(hba->dev, "%s: unable to get TX_FSM_STATE, err %d\n",
 				__func__, err);
 	} else if (tx_fsm_val != TX_FSM_HIBERN8) {
-		err = tx_fsm_val;
-		dev_err(hba->dev, "%s: invalid TX_FSM_STATE = %d\n",
-				__func__, err);
+		err = -ETIMEDOUT;
+		dev_err(hba->dev, "%s: invalid TX_FSM_STATE = %u\n",
+			__func__, tx_fsm_val);
 	}
 
 	return err;
@@ -639,8 +642,12 @@ static int ufs_qcom_hce_enable_notify(struct ufs_hba *hba,
 	case POST_CHANGE:
 		/* check if UFS PHY moved from DISABLED to HIBERN8 */
 		err = ufs_qcom_check_hibern8(hba);
+		if (err)
+			return err;
 		ufs_qcom_enable_hw_clk_gating(hba);
-		ufs_qcom_ice_enable(host);
+		err = ufs_qcom_ice_enable(host);
+		if (err)
+			return err;
 		ufs_qcom_config_ice_allocator(host);
 		break;
 	default:
@@ -662,8 +669,7 @@ static int ufs_qcom_fw_managed_hce_enable_notify(struct ufs_hba *hba,
 		break;
 	case POST_CHANGE:
 		ufs_qcom_enable_hw_clk_gating(hba);
-		ufs_qcom_ice_enable(host);
-		break;
+		return ufs_qcom_ice_enable(host);
 	default:
 		dev_err(hba->dev, "Invalid status %d\n", status);
 		return -EINVAL;

-- 
2.47.3

