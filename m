From: Sirius Crimson <crimson1984@foxmail.com>
Date: Wed, 30 Dec 2026 12:57:45 +0800
Subject: [PATCH net] net: ipa: keep IPA powered across modem shutdown and
 boot
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-sm8650-ipa-ssr-pm-v1-1-1fa40e06bf84@foxmail.com>
X-B4-Tracking: v=1; b=H4sIAEiPNGsC/x3MQQqAIBBA0avErBtQK4muEi3KxpqFJk5EEN09a
 fkW/z8glJkEhuqBTBcLH7FA1xW4fY4bIa/FYJSx2jQKJfS2U8hpRpGMKSAp69rFa+t9A6VLmTz
 f/3OESCdM7/sBTcbB7GgAAAA=
X-Change-ID: 20261230-sm8650-ipa-ssr-pm-e06c4bf16ff3
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Sirius Crimson <crimson1984@foxmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798606672; l=9286;
 i=crimson1984@foxmail.com; s=20261230; h=from:subject:message-id;
 bh=dUhUovMW94MOt3GGUVAniFpXNc1xyYobm7MdNokeJhU=;
 b=R78Vt4QwSpbsNsIH1NZ6Z4Xe3BAHOcdHyaw3Hwcby52IN5L4SpWq2lxit0e5cHFeZXGFC1NCh
 W5FToj4ro4cDqTaXj+0weusb9Rj/HNUyr1iY+IqQxYkulk8FaJ2OH+j
X-Developer-Key: i=crimson1984@foxmail.com; a=ed25519;
 pk=Vh5nVWrfRy/LcI5rN1cHSVP6EOgYk0snlrCyp5JKRIo=
X-Endpoint-Received: by B4 Relay for crimson1984@foxmail.com/20261230 with auth_id=2052
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An idle IPA device can enter runtime suspend while the modem still
requires IPA clocks during an orderly shutdown or during modem boot
before the next QMI handshake completes. On Qualcomm SM8650 (tested on
Xiaomi MIX Flip), gating IPA power during these windows can reset the
SoC.

In addition, ipa_modem_notify() currently handles an orderly
QCOM_SSR_BEFORE_SHUTDOWN identically to a crash by immediately resetting
modem endpoints, routing/filtering tables, and modem-owned IPA local
memory, even though the modem still accesses those resources until
remoteproc finishes stopping it.

Keep IPA powered across both transitions and defer modem resource reset
for orderly shutdowns:

- Serialize SSR notifications, QMI startup (ipa_modem_start()), and
  teardown (ipa_modem_deconfig()) with a new ipa->modem_lock mutex so a
  late QMI response cannot reopen the netdev once shutdown has begun.
- On QCOM_SSR_BEFORE_POWERUP, acquire a runtime PM reference
  (modem_powerup_held) and release it once ipa_modem_start() registers
  the netdev.
- On an orderly QCOM_SSR_BEFORE_SHUTDOWN, disable SMP2P setup IRQs,
  acquire a shutdown runtime PM reference (modem_shutdown_pending), and
  quiesce only the AP-side netdev via ipa_modem_stop(). Use
  disable_work_sync() there so runtime resume during netdev teardown
  cannot re-queue the TX wake work.
- Defer ipa_modem_reset() until QCOM_SSR_AFTER_SHUTDOWN for orderly
  shutdowns while preserving immediate reset on modem crashes, and
  balance both runtime PM references on interrupted transitions and
  driver teardown.

Note: Codex was used to assist with drafting the patch and commit
message based on SM8650 Xiaomi MIX Flip SSR testing; the changes were
reviewed and verified by the author.

Signed-off-by: Sirius Crimson <crimson1984@foxmail.com>
---
 drivers/net/ipa/ipa.h       |  7 ++++
 drivers/net/ipa/ipa_main.c  |  1 +
 drivers/net/ipa/ipa_modem.c | 96 ++++++++++++++++++++++++++++++++++++++-------
 3 files changed, 89 insertions(+), 15 deletions(-)

diff --git a/drivers/net/ipa/ipa.h b/drivers/net/ipa/ipa.h
index 7ef10a4ff35e1dd4ba2e08bc456028539709cb01..8215c3a86b0170a03d0ac3d50e27b8e5080df062 100644
--- a/drivers/net/ipa/ipa.h
+++ b/drivers/net/ipa/ipa.h
@@ -6,6 +6,7 @@
 #ifndef _IPA_H_
 #define _IPA_H_
 
+#include <linux/mutex.h>
 #include <linux/notifier.h>
 #include <linux/types.h>
 
@@ -66,6 +67,9 @@ struct ipa_smp2p;
  * @channel_map:	Mapping of GSI channel to IPA endpoint
  * @name_map:		Mapping of IPA endpoint name to IPA endpoint
  * @setup_complete:	Flag indicating whether setup stage has completed
+ * @modem_shutdown_pending: Power held until modem shutdown and IPA reset
+ * @modem_powerup_held: Power held until the modem QMI handshake completes
+ * @modem_lock:		Serialize QMI startup with SSR notifications
  * @modem_state:	State of modem (stopped, running)
  * @modem_netdev:	Network device structure used for modem
  * @qmi:		QMI information
@@ -125,7 +129,10 @@ struct ipa {
 	struct ipa_endpoint *name_map[IPA_ENDPOINT_COUNT];
 
 	bool setup_complete;
+	bool modem_shutdown_pending;
+	bool modem_powerup_held;
 
+	struct mutex modem_lock;	/* Protects both modem power votes */
 	atomic_t modem_state;		/* enum ipa_modem_state */
 	struct net_device *modem_netdev;
 	struct ipa_qmi qmi;
diff --git a/drivers/net/ipa/ipa_main.c b/drivers/net/ipa/ipa_main.c
index fd1c2dae1c552fe67bde54927e95612870950c28..03af595993c72e277dfcfd4d014392afcc3d48f4 100644
--- a/drivers/net/ipa/ipa_main.c
+++ b/drivers/net/ipa/ipa_main.c
@@ -854,6 +854,7 @@ static int ipa_probe(struct platform_device *pdev)
 	ipa->version = data->version;
 	ipa->modem_route_count = data->modem_route_count;
 	init_completion(&ipa->completion);
+	mutex_init(&ipa->modem_lock);
 
 	ret = ipa_reg_init(ipa, pdev);
 	if (ret)
diff --git a/drivers/net/ipa/ipa_modem.c b/drivers/net/ipa/ipa_modem.c
index d84c1dbd3b1a845de51d5d506d7405a5756cc3aa..dc0f54ed2c953b80db3a9866613f498da37d330c 100644
--- a/drivers/net/ipa/ipa_modem.c
+++ b/drivers/net/ipa/ipa_modem.c
@@ -311,6 +311,39 @@ void ipa_modem_resume(struct net_device *netdev)
 	(void)queue_pm_work(&priv->work);
 }
 
+/* Balance each successful vote once, including interrupted boot cycles. */
+static void ipa_modem_pm_release_flag(struct ipa *ipa, bool *held)
+{
+	lockdep_assert_held(&ipa->modem_lock);
+
+	if (!*held)
+		return;
+
+	pm_runtime_mark_last_busy(ipa->dev);
+	(void)pm_runtime_put_autosuspend(ipa->dev);
+	*held = false;
+}
+
+static void ipa_modem_pm_hold(struct ipa *ipa, bool *held, const char *phase)
+{
+	struct device *dev = ipa->dev;
+	int ret;
+
+	lockdep_assert_held(&ipa->modem_lock);
+
+	if (*held)
+		return;
+
+	ret = pm_runtime_get_sync(dev);
+	if (ret < 0) {
+		pm_runtime_put_noidle(dev);
+		dev_err(dev, "error %d powering IPA for modem %s\n", ret, phase);
+		return;
+	}
+
+	*held = true;
+}
+
 int ipa_modem_start(struct ipa *ipa)
 {
 	enum ipa_modem_state state;
@@ -318,6 +351,11 @@ int ipa_modem_start(struct ipa *ipa)
 	struct ipa_priv *priv;
 	int ret;
 
+	/* A late QMI response must not reopen the netdev during shutdown. */
+	guard(mutex)(&ipa->modem_lock);
+	if (ipa->modem_shutdown_pending)
+		return 0;
+
 	/* Only attempt to start the modem if it's stopped */
 	state = atomic_cmpxchg(&ipa->modem_state, IPA_MODEM_STATE_STOPPED,
 			       IPA_MODEM_STATE_STARTING);
@@ -361,6 +399,9 @@ int ipa_modem_start(struct ipa *ipa)
 		atomic_set(&ipa->modem_state, IPA_MODEM_STATE_RUNNING);
 	smp_mb__after_atomic();
 
+	if (!ret)
+		ipa_modem_pm_release_flag(ipa, &ipa->modem_powerup_held);
+
 	return ret;
 }
 
@@ -385,7 +426,8 @@ int ipa_modem_stop(struct ipa *ipa)
 	if (netdev) {
 		struct ipa_priv *priv = netdev_priv(netdev);
 
-		cancel_work_sync(&priv->work);
+		/* Stopping an open netdev can itself trigger runtime resume. */
+		disable_work_sync(&priv->work);
 		/* If it was opened, stop it first */
 		if (netdev->flags & IFF_UP)
 			(void)ipa_stop(netdev);
@@ -404,18 +446,15 @@ int ipa_modem_stop(struct ipa *ipa)
 	return 0;
 }
 
-/* Treat a "clean" modem stop the same as a crash */
-static void ipa_modem_crashed(struct ipa *ipa)
+/* Reset modem-owned IPA resources after a crash or orderly shutdown. */
+static void ipa_modem_reset(struct ipa *ipa)
 {
 	struct device *dev = ipa->dev;
 	int ret;
 
-	/* Prevent the modem from triggering a call to ipa_setup() */
-	ipa_smp2p_irq_disable_setup(ipa);
-
 	ret = pm_runtime_get_sync(dev);
 	if (ret < 0) {
-		dev_err(dev, "error %d getting power to handle crash\n", ret);
+		dev_err(dev, "error %d getting power for modem reset\n", ret);
 		goto out_power_put;
 	}
 
@@ -454,34 +493,57 @@ static int ipa_modem_notify(struct notifier_block *nb, unsigned long action,
 	struct ipa *ipa = container_of(nb, struct ipa, nb);
 	struct qcom_ssr_notify_data *notify_data = data;
 	struct device *dev = ipa->dev;
+	int ret;
+
+	guard(mutex)(&ipa->modem_lock);
 
 	switch (action) {
 	case QCOM_SSR_BEFORE_POWERUP:
-		dev_info(dev, "received modem starting event\n");
+		ipa_modem_pm_release_flag(ipa, &ipa->modem_shutdown_pending);
+		ipa_modem_pm_hold(ipa, &ipa->modem_powerup_held, "powerup");
 		ipa_uc_power(ipa);
 		ipa_smp2p_notify_reset(ipa);
 		break;
 
 	case QCOM_SSR_AFTER_POWERUP:
-		dev_info(dev, "received modem running event\n");
 		break;
 
 	case QCOM_SSR_BEFORE_SHUTDOWN:
-		dev_info(dev, "received modem %s event\n",
-			 notify_data->crashed ? "crashed" : "stopping");
-		if (ipa->setup_complete)
-			ipa_modem_crashed(ipa);
+		if (!ipa->setup_complete)
+			goto release_power;
+
+		ipa_smp2p_irq_disable_setup(ipa);
+		if (notify_data->crashed) {
+			ipa_modem_reset(ipa);
+			goto release_power;
+		}
+
+		/* The modem still needs IPA clocks, tables and local memory
+		 * until remoteproc stops it.  Quiesce only the AP side now.
+		 */
+		ipa_modem_pm_hold(ipa, &ipa->modem_shutdown_pending, "shutdown");
+		ipa_modem_pm_release_flag(ipa, &ipa->modem_powerup_held);
+		ret = ipa_modem_stop(ipa);
+		if (ret)
+			dev_err(dev, "error %d stopping modem netdev\n", ret);
 		break;
 
 	case QCOM_SSR_AFTER_SHUTDOWN:
-		dev_info(dev, "received modem offline event\n");
-		break;
+		if (ipa->modem_shutdown_pending && ipa->setup_complete)
+			ipa_modem_reset(ipa);
+		goto release_power;
 
 	default:
 		dev_err(dev, "received unrecognized event %lu\n", action);
 		break;
 	}
 
+	return NOTIFY_OK;
+
+release_power:
+	ipa_modem_pm_release_flag(ipa, &ipa->modem_shutdown_pending);
+	ipa_modem_pm_release_flag(ipa, &ipa->modem_powerup_held);
+
 	return NOTIFY_OK;
 }
 
@@ -509,6 +571,10 @@ void ipa_modem_deconfig(struct ipa *ipa)
 	if (ret)
 		dev_err(dev, "error %d unregistering notifier", ret);
 
+	guard(mutex)(&ipa->modem_lock);
+	ipa_modem_pm_release_flag(ipa, &ipa->modem_shutdown_pending);
+	ipa_modem_pm_release_flag(ipa, &ipa->modem_powerup_held);
+
 	ipa->notifier = NULL;
 	memset(&ipa->nb, 0, sizeof(ipa->nb));
 }

---
base-commit: a522a9955927556602df5ed2d8be68cd72531f16
change-id: 20261230-sm8650-ipa-ssr-pm-e06c4bf16ff3

Best regards,
-- 
Sirius Crimson <crimson1984@foxmail.com>

