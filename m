From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:47 +0200
Subject: [PATCH v2 15/35] usb: typec: ucsi: handle the Attention VDO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-15-1f61ceb72f8f@oss.qualcomm.com>
References: <20261226-ucsi-glink-altmode-v2-0-1f61ceb72f8f@oss.qualcomm.com>
In-Reply-To: <20261226-ucsi-glink-altmode-v2-0-1f61ceb72f8f@oss.qualcomm.com>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 RD Babiera <rdbabiera@google.com>, Benson Leung <bleung@chromium.org>, 
 Abhishek Pandit-Subedi <abhishekpandit@chromium.org>, 
 Pengyu Luo <mitltlatltl@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, Jameson Thies <jthies@google.com>, 
 Andrei Kuchynski <akuchynski@chromium.org>, 
 Tzung-Bi Shih <tzungbi@kernel.org>, Sven Peter <sven@kernel.org>, 
 Guenter Roeck <groeck@chromium.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>
Cc: linux-usb@vger.kernel.org, chrome-platform@lists.linux.dev, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=10880;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=M74F+xFl67E9uMalDYGjfwXJGOURNIHbz8GWmoqCwzo=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SY+tuITcI4qWWLblyBI0UwgJUyrz7SL5Ogs
 jc52RZP5G6JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EmAAKCRCLPIo+Aiko
 1YiNB/9AJ8E3hvP2HKQ9NJDmU17MANs/47MyssZDoEEyZtSKAgu0nyOojDwqH/qsfGDfg+3gJrE
 tvoDLe7WxMYXUiaW/LDEEKvVTFgN8SJAqjobeBprVElRlA2QcZrKmvmyBgzFXOi4DaxTS1EKe8r
 vMAu1s2lOd1lC+jfp6jgKcshJXPRKbhQ9nfwHbAe894tJLJMJMYi5c961azIaA3QjKbouxyr1Ot
 qRGVMKswDtfxyqV2VjpAtdeNU/+jCz6LOZHq8m3c1XOQi4wlK57lUU4jJWq8toVcrQjEsoBBxaA
 0S6/Gz2j+5db9nT4lC8TfX4YSFgOLvwK+9GR1MJv09dU1PmY
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since UCSI 2.0 the PPM can pass the Attention messages from the partner
with GET_ATTENTION_VDO, for DisplayPort carrying the DP Status with the
HPD state. The core enables the Attention notification, but ignores the
change, so the DisplayPort alternate mode driver never sees HPD unless
the OPM sends the VDMs itself. With a PPM entering the mode on its own,
without alternate mode override, the driver never configures the mode
either.

Read the Attention VDO on the Attention change and pass it to the port
alternate mode. For DisplayPort, use the reported status in place of the
guessed one. If the PPM has entered the mode, let the driver configure
it once the status is known; the PPM has already done that, so the
Configure command is just acknowledged. The driver can't get an
Attention before the Enter ACK: if the driver enters first, the Status
Update carries the status instead, otherwise the Enter fails and the
Attention configures the mode.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/displayport.c | 124 ++++++++++++++++++++++++++++++-----
 drivers/usb/typec/ucsi/ucsi.c        |  41 ++++++++++++
 drivers/usb/typec/ucsi/ucsi.h        |  15 +++++
 3 files changed, 164 insertions(+), 16 deletions(-)

diff --git a/drivers/usb/typec/ucsi/displayport.c b/drivers/usb/typec/ucsi/displayport.c
index 4f2fc9b07e6d..424677b176bb 100644
--- a/drivers/usb/typec/ucsi/displayport.c
+++ b/drivers/usb/typec/ucsi/displayport.c
@@ -24,6 +24,12 @@ struct ucsi_dp {
 
 	bool override;
 	bool initialized;
+	bool status_valid;
+	bool enter_deferred;
+	bool attention_pending;
+	bool attention_sent;
+	u32 status;
+	u32 status_reported;
 
 	u32 header;
 	u32 *vdo_data;
@@ -61,6 +67,9 @@ static int ucsi_displayport_enter(struct typec_altmode *alt, u32 *vdo)
 	if (!dp->override && dp->initialized) {
 		dp->initialized = false;
 		dp->data.conf = 0;
+		dp->enter_deferred = false;
+		dp->attention_sent = false;
+		dp->status_reported = 0;
 	}
 
 	command = UCSI_GET_CURRENT_CAM | UCSI_CONNECTOR_NUMBER(dp->con->num);
@@ -76,9 +85,25 @@ static int ucsi_displayport_enter(struct typec_altmode *alt, u32 *vdo)
 		else
 			ret = -EINVAL;
 
-		goto err_unlock;
+		if (ret)
+			goto err_unlock;
+
+		/* Entered by the PPM, ACK it once there is a status to report */
+		if (!dp->status_valid) {
+			dp->enter_deferred = true;
+			goto err_unlock;
+		}
+
+		/* The Attention already sent configures the mode */
+		if (dp->attention_sent) {
+			ret = -EBUSY;
+			goto err_unlock;
+		}
 	}
 
+	/* The Status Update reports the status instead */
+	dp->attention_pending = false;
+
 	/*
 	 * We can't send the New CAM command yet to the PPM as it needs the
 	 * configuration value as well. Pretending that we have now entered the
@@ -152,31 +177,40 @@ static int ucsi_displayport_exit(struct typec_altmode *alt)
 }
 
 /*
- * We do not actually have access to the Status Update VDO, so we have to guess
- * things.
+ * Unless the PPM reported the partner's status with an Attention, we do not
+ * have access to the Status Update VDO, so we have to guess things.
  */
-static int ucsi_displayport_status_update(struct ucsi_dp *dp)
+static u32 ucsi_displayport_get_status(struct ucsi_dp *dp)
 {
 	u32 cap = dp->alt->vdo;
+	u32 status = DP_STATUS_ENABLED;
 
-	dp->data.status = DP_STATUS_ENABLED;
+	if (dp->status_valid)
+		return dp->status & ~DP_STATUS_IRQ_HPD;
 
 	/*
 	 * If pin assignment D is supported, claiming always
 	 * that Multi-function is preferred.
 	 */
 	if (DP_CAP_CAPABILITY(cap) & DP_CAP_UFP_D) {
-		dp->data.status |= DP_STATUS_CON_DFP_D;
+		status |= DP_STATUS_CON_DFP_D;
 
 		if (DP_CAP_UFP_D_PIN_ASSIGN(cap) & BIT(DP_PIN_ASSIGN_D))
-			dp->data.status |= DP_STATUS_PREFER_MULTI_FUNC;
+			status |= DP_STATUS_PREFER_MULTI_FUNC;
 	} else {
-		dp->data.status |= DP_STATUS_CON_UFP_D;
+		status |= DP_STATUS_CON_UFP_D;
 
 		if (DP_CAP_DFP_D_PIN_ASSIGN(cap) & BIT(DP_PIN_ASSIGN_D))
-			dp->data.status |= DP_STATUS_PREFER_MULTI_FUNC;
+			status |= DP_STATUS_PREFER_MULTI_FUNC;
 	}
 
+	return status;
+}
+
+static int ucsi_displayport_status_update(struct ucsi_dp *dp)
+{
+	dp->data.status = ucsi_displayport_get_status(dp);
+	dp->status_reported = dp->data.status;
 	dp->vdo_data = &dp->data.status;
 	dp->vdo_size = 2;
 
@@ -252,6 +286,10 @@ static int ucsi_displayport_vdm(struct typec_altmode *alt,
 					ucsi_altmode_update_active(dp->con);
 				else
 					dp->initialized = true;
+
+				if (dp->status_valid &&
+				    (dp->status ^ dp->status_reported) & DP_STATUS_HPD_STATE)
+					dp->attention_pending = true;
 			}
 			break;
 		default:
@@ -279,16 +317,33 @@ static const struct typec_altmode_ops ucsi_displayport_ops = {
 static void ucsi_displayport_work(struct work_struct *work)
 {
 	struct ucsi_dp *dp = container_of(work, struct ucsi_dp, work);
+	u32 status;
 	int ret;
 
-	ret = typec_altmode_vdm(dp->alt, dp->header,
-				dp->vdo_data, dp->vdo_size);
-	if (ret)
-		dev_err(&dp->alt->dev, "VDM 0x%x failed\n", dp->header);
+	if (dp->header) {
+		ret = typec_altmode_vdm(dp->alt, dp->header,
+					dp->vdo_data, dp->vdo_size);
+		if (ret)
+			dev_err(&dp->alt->dev, "VDM 0x%x failed\n", dp->header);
 
-	dp->vdo_data = NULL;
-	dp->vdo_size = 0;
-	dp->header = 0;
+		dp->vdo_data = NULL;
+		dp->vdo_size = 0;
+		dp->header = 0;
+	}
+
+	if (!dp->attention_pending || !ucsi_con_mutex_lock(dp->con))
+		return;
+
+	dp->attention_pending = false;
+	if (!dp->initialized)
+		dp->attention_sent = true;
+	status = dp->status;
+	dp->status &= ~DP_STATUS_IRQ_HPD;
+	dp->status_reported = status;
+
+	ucsi_con_mutex_unlock(dp->con);
+
+	typec_altmode_attention(dp->alt, status);
 }
 
 void ucsi_displayport_remove_partner(struct typec_altmode *alt)
@@ -307,6 +362,43 @@ void ucsi_displayport_remove_partner(struct typec_altmode *alt)
 	dp->data.conf = 0;
 	dp->data.status = 0;
 	dp->initialized = false;
+	dp->status_valid = false;
+	dp->enter_deferred = false;
+	dp->attention_pending = false;
+	dp->attention_sent = false;
+	dp->status = 0;
+	dp->status_reported = 0;
+}
+
+/* Called with the connector lock held */
+void ucsi_displayport_attention(struct typec_altmode *alt, u32 status)
+{
+	const struct typec_altmode *partner;
+	struct ucsi_dp *dp;
+
+	dp = typec_altmode_get_drvdata(alt);
+	if (!dp)
+		return;
+
+	dp->status = status;
+	dp->status_valid = true;
+
+	/*
+	 * Entering the mode reports the status, unless the mode is active
+	 * already or the driver waits for the status.
+	 */
+	partner = typec_altmode_get_partner(alt);
+	if (!dp->initialized && !dp->enter_deferred &&
+	    !(partner && partner->active))
+		return;
+
+	if (dp->enter_deferred) {
+		dp->enter_deferred = false;
+		ucsi_altmode_update_active(dp->con);
+	}
+
+	dp->attention_pending = true;
+	schedule_work(&dp->work);
 }
 
 struct typec_altmode *ucsi_register_displayport(struct ucsi_connector *con,
diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index 9d28d9d9d5c6..e18c32d06e31 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -12,6 +12,7 @@
 #include <linux/module.h>
 #include <linux/delay.h>
 #include <linux/slab.h>
+#include <linux/usb/pd_vdo.h>
 #include <linux/usb/typec_dp.h>
 #include <linux/usb/typec_tbt.h>
 
@@ -1464,6 +1465,43 @@ static int ucsi_check_cable(struct ucsi_connector *con)
 	return 0;
 }
 
+static bool ucsi_attention_supported(struct ucsi *ucsi)
+{
+	if (!(ucsi->cap.features & UCSI_CAP_GET_ATTENTION_VDO))
+		return false;
+
+	return ucsi->version >= UCSI_VERSION_2_0;
+}
+
+static void ucsi_handle_attention(struct ucsi_connector *con)
+{
+	struct ucsi_attention_vdo att = {};
+	struct typec_altmode *alt;
+	u64 command;
+	int ret;
+
+	command = UCSI_GET_ATTENTION_VDO | UCSI_CONNECTOR_NUMBER(con->num);
+	ret = ucsi_send_command(con->ucsi, command, &att, sizeof(att));
+	if (ret < 0) {
+		dev_err(con->ucsi->dev, "con%d: GET_ATTENTION_VDO failed (%d)\n",
+			con->num, ret);
+		return;
+	}
+
+	if (ret < sizeof(att) || !UCSI_ATTENTION_NUM_VDOS(att.flags) ||
+	    att.alt_mode_index >= UCSI_MAX_ALTMODES)
+		return;
+
+	alt = con->port_altmode[att.alt_mode_index];
+	if (!alt || alt->svid != PD_VDO_VID(att.header))
+		return;
+
+	if (alt->svid == USB_TYPEC_DP_SID)
+		ucsi_displayport_attention(alt, att.vdo);
+	else
+		typec_altmode_attention(alt, att.vdo);
+}
+
 static void ucsi_handle_connector_change(struct work_struct *work)
 {
 	struct ucsi_connector *con = container_of(work, struct ucsi_connector,
@@ -1552,6 +1590,9 @@ static void ucsi_handle_connector_change(struct work_struct *work)
 	if (change & UCSI_CONSTAT_CAM_CHANGE)
 		ucsi_partner_task(con, ucsi_check_altmodes, 1, HZ);
 
+	if ((change & UCSI_CONSTAT_ATTENTION_CHANGE) && ucsi_attention_supported(con->ucsi))
+		ucsi_handle_attention(con);
+
 	if (change & (UCSI_CONSTAT_BC_CHANGE | UCSI_CONSTAT_SINK_PATH_CHANGE))
 		ucsi_port_psy_changed(con);
 
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index c695b7e7420d..59a6967d1b4f 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -284,6 +284,15 @@ struct ucsi_altmode {
 	u32 mid;
 } __packed;
 
+/* Data structure filled by PPM in response to GET_ATTENTION_VDO command. */
+struct ucsi_attention_vdo {
+	u16 alt_mode_index;
+	u8 flags;
+#define UCSI_ATTENTION_NUM_VDOS(_f_)	((_f_) & GENMASK(2, 0))
+	u32 header;
+	u32 vdo;
+} __packed;
+
 /* Data structure filled by PPM in response to GET_CABLE_PROPERTY command. */
 struct ucsi_cable_property {
 	u16 speed_supported;
@@ -389,6 +398,7 @@ struct ucsi_cable_property {
 /* Connector Status Change Bits.  */
 #define UCSI_CONSTAT_EXT_SUPPLY_CHANGE		BIT(1)
 #define UCSI_CONSTAT_POWER_OPMODE_CHANGE	BIT(2)
+#define UCSI_CONSTAT_ATTENTION_CHANGE		BIT(3)
 #define UCSI_CONSTAT_PDOS_CHANGE		BIT(5)
 #define UCSI_CONSTAT_POWER_LEVEL_CHANGE		BIT(6)
 #define UCSI_CONSTAT_PD_RESET_COMPLETE		BIT(7)
@@ -611,6 +621,8 @@ ucsi_register_displayport(struct ucsi_connector *con,
 
 void ucsi_displayport_remove_partner(struct typec_altmode *adev);
 
+void ucsi_displayport_attention(struct typec_altmode *alt, u32 status);
+
 #else
 static inline struct typec_altmode *
 ucsi_register_displayport(struct ucsi_connector *con,
@@ -622,6 +634,9 @@ ucsi_register_displayport(struct ucsi_connector *con,
 
 static inline void
 ucsi_displayport_remove_partner(struct typec_altmode *adev) { }
+
+static inline void
+ucsi_displayport_attention(struct typec_altmode *alt, u32 status) { }
 #endif /* CONFIG_TYPEC_DP_ALTMODE */
 
 #if IS_ENABLED(CONFIG_TYPEC_TBT_ALTMODE)

-- 
2.47.3

