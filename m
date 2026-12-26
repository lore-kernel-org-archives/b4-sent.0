From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:48 +0200
Subject: [PATCH v2 16/35] usb: typec: ucsi: displayport: follow the
 configuration chosen by the PPM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-16-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=7684;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=a3kK0JzErL3uhpMmdWTl4IaaL/RlCGEDndHzh6aXWbY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SZmd1KUkq/YfJphuJiVSM7tYjI1mIHbdvJL
 crW9gTOsyOJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EmQAKCRCLPIo+Aiko
 1UVVB/9U+Mqfp6kwga+4Z8fSBCntmV4pk9mH7WLpme/UV/XzxlziWUHIhETw1pxMPlUTRiNxGut
 33Zo8gqX+JP2KnBH9HCrg+GasXdWoXrpKTk24DKRNp077Qm9l08XCKdrNJ6FCa77uEgSSnLjC7C
 A74E1Bro0zoLC250xPOGjGhmx1SokdJmuQCtzv1tBhSamoNBS0IkAAKH2W9aB4pKVHwXaDnlfco
 205PxyZowc2OHyPmkpwqqVOuH6l42LGkjiOQLgN5m+Yq19/EM2piFpbB9ieqx7DiSwEvzILAuhN
 dU5C/epvtAAnKqfNHnrMJoqaCbM6aDlVsqawycf25zIMqdyr
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A PPM without alternate mode override selects the pin assignment
itself, while the DisplayPort alternate mode driver selects one from the
port and partner capabilities, and the Configure command is acknowledged
without reaching the PPM. The mux can then be set up for a different pin
assignment than the one the PPM uses. Once the mode is configured, any
following Configure command is refused, so a change made by the PPM
can't be followed either.

Since UCSI 2.0 the PPM reports the current configuration with
GET_CAM_CS. Before the driver selects the pin assignment, limit the
port to the one the PPM has configured, and acknowledge only a Configure
command matching it. Until the PPM has entered the mode, make the
driver wait for it instead of pretending the mode was entered.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/displayport.c | 80 +++++++++++++++++++++++++++++++++++-
 drivers/usb/typec/ucsi/ucsi.c        |  8 ++++
 drivers/usb/typec/ucsi/ucsi.h        | 10 +++++
 3 files changed, 97 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/ucsi/displayport.c b/drivers/usb/typec/ucsi/displayport.c
index 424677b176bb..330373bd3cc7 100644
--- a/drivers/usb/typec/ucsi/displayport.c
+++ b/drivers/usb/typec/ucsi/displayport.c
@@ -6,6 +6,7 @@
  * Author: Heikki Krogerus <heikki.krogerus@linux.intel.com>
  */
 
+#include <linux/bitfield.h>
 #include <linux/usb/typec_dp.h>
 #include <linux/usb/pd_vdo.h>
 
@@ -21,6 +22,8 @@ struct ucsi_dp {
 	struct typec_altmode *alt;
 	struct work_struct work;
 	int offset;
+	u8 pin_assignments;
+	u32 ppm_conf;
 
 	bool override;
 	bool initialized;
@@ -51,6 +54,64 @@ struct ucsi_dp {
  * -EOPNOTSUPP.
  */
 
+static bool ucsi_displayport_follows_ppm(struct ucsi_dp *dp)
+{
+	return !dp->override && ucsi_cam_cs_supported(dp->con->ucsi);
+}
+
+static void ucsi_displayport_follow_ppm(struct ucsi_dp *dp)
+{
+	struct ucsi_connector *con = dp->con;
+	struct ucsi_cam_cs cs = {};
+	u8 pins = 0;
+	u64 command;
+	u8 cur;
+	int ret;
+
+	if (!ucsi_displayport_follows_ppm(dp))
+		return;
+
+	dp->ppm_conf = 0;
+
+	command = UCSI_GET_CURRENT_CAM | UCSI_CONNECTOR_NUMBER(con->num);
+	ret = ucsi_send_command(con->ucsi, command, &cur, sizeof(cur));
+	if (ret < 0 || cur >= UCSI_MAX_ALTMODES || con->port_altmode[cur] != dp->alt)
+		goto out;
+
+	command = UCSI_GET_CAM_CS | UCSI_CONNECTOR_NUMBER(con->num) |
+		  FIELD_PREP(UCSI_GET_CAM_CS_OFFSET_MASK, cur);
+	ret = ucsi_send_command(con->ucsi, command, &cs, sizeof(cs));
+	if (ret < 0) {
+		dev_err(&dp->alt->dev, "GET_CAM_CS failed (%d)\n", ret);
+		goto out;
+	}
+
+	if (ret < offsetof(struct ucsi_cam_cs, vdo[1]) || cs.cur != cur || !cs.num_vdos)
+		goto out;
+
+	dp->ppm_conf = cs.vdo[0];
+	pins = DP_CONF_GET_PIN_ASSIGN(dp->ppm_conf) & dp->pin_assignments;
+
+out:
+	if (!pins)
+		pins = dp->pin_assignments;
+
+	/* Make the alternate mode driver pick the pin assignment the PPM uses */
+	dp->alt->vdo &= ~GENMASK(23, 8);
+	dp->alt->vdo |= FIELD_PREP(GENMASK(15, 8), pins) |
+			FIELD_PREP(GENMASK(23, 16), pins);
+}
+
+/* Only the pin assignment chosen by the PPM can be configured */
+static bool ucsi_displayport_conf_mismatch(struct ucsi_dp *dp, int cmd,
+					   const u32 *data, int count)
+{
+	if (cmd != DP_CMD_CONFIGURE || count < 2)
+		return false;
+
+	return DP_CONF_GET_PIN_ASSIGN(data[0]) != DP_CONF_GET_PIN_ASSIGN(dp->ppm_conf);
+}
+
 static int ucsi_displayport_enter(struct typec_altmode *alt, u32 *vdo)
 {
 	struct ucsi_dp *dp = typec_altmode_get_drvdata(alt);
@@ -79,6 +140,12 @@ static int ucsi_displayport_enter(struct typec_altmode *alt, u32 *vdo)
 			goto err_unlock;
 	}
 
+	/* The PPM enters the mode on its own, wait for it */
+	if (cur == 0xff && ucsi_displayport_follows_ppm(dp)) {
+		ret = -EBUSY;
+		goto err_unlock;
+	}
+
 	if (cur != 0xff) {
 		if (cur < UCSI_MAX_ALTMODES)
 			ret = dp->con->port_altmode[cur] == alt ? 0 : -EBUSY;
@@ -209,6 +276,8 @@ static u32 ucsi_displayport_get_status(struct ucsi_dp *dp)
 
 static int ucsi_displayport_status_update(struct ucsi_dp *dp)
 {
+	ucsi_displayport_follow_ppm(dp);
+
 	dp->data.status = ucsi_displayport_get_status(dp);
 	dp->status_reported = dp->data.status;
 	dp->vdo_data = &dp->data.status;
@@ -240,7 +309,9 @@ static int ucsi_displayport_vdm(struct typec_altmode *alt,
 	if (!ucsi_con_mutex_lock(dp->con))
 		return -ENOTCONN;
 
-	if (!dp->override && dp->initialized) {
+	if (!dp->override &&
+	    (ucsi_displayport_follows_ppm(dp) ?
+	     ucsi_displayport_conf_mismatch(dp, cmd, data, count) : dp->initialized)) {
 		const struct typec_altmode *p = typec_altmode_get_partner(alt);
 
 		dev_warn(&p->dev,
@@ -368,6 +439,10 @@ void ucsi_displayport_remove_partner(struct typec_altmode *alt)
 	dp->attention_sent = false;
 	dp->status = 0;
 	dp->status_reported = 0;
+	dp->ppm_conf = 0;
+	dp->alt->vdo &= ~GENMASK(23, 8);
+	dp->alt->vdo |= FIELD_PREP(GENMASK(15, 8), dp->pin_assignments) |
+			FIELD_PREP(GENMASK(23, 16), dp->pin_assignments);
 }
 
 /* Called with the connector lock held */
@@ -383,6 +458,8 @@ void ucsi_displayport_attention(struct typec_altmode *alt, u32 status)
 	dp->status = status;
 	dp->status_valid = true;
 
+	ucsi_displayport_follow_ppm(dp);
+
 	/*
 	 * Entering the mode reports the status, unless the mode is active
 	 * already or the driver waits for the status.
@@ -429,6 +506,7 @@ struct typec_altmode *ucsi_register_displayport(struct ucsi_connector *con,
 
 	INIT_WORK(&dp->work, ucsi_displayport_work);
 	dp->override = override;
+	dp->pin_assignments = all_assignments;
 	dp->offset = offset;
 	dp->con = con;
 	dp->alt = alt;
diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index e18c32d06e31..f1b1ca5fd448 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -1465,6 +1465,14 @@ static int ucsi_check_cable(struct ucsi_connector *con)
 	return 0;
 }
 
+bool ucsi_cam_cs_supported(struct ucsi *ucsi)
+{
+	if (!(ucsi->cap.features & UCSI_CAP_ALT_MODE_DETAILS))
+		return false;
+
+	return ucsi->version >= UCSI_VERSION_2_0;
+}
+
 static bool ucsi_attention_supported(struct ucsi *ucsi)
 {
 	if (!(ucsi->cap.features & UCSI_CAP_GET_ATTENTION_VDO))
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index 59a6967d1b4f..2526572915df 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -243,6 +243,7 @@ void ucsi_connector_change(struct ucsi *ucsi, u8 num);
 #define UCSI_SET_NEW_CAM_AM_MASK		(0xff << 24)
 #define UCSI_SET_NEW_CAM_SET_AM(x)		(((x) & 0xff) << 24)
 #define UCSI_CMD_CONNECTOR_MASK			(0x7)
+#define UCSI_GET_CAM_CS_OFFSET_MASK		GENMASK_ULL(31, 24)
 
 /* Data structure filled by PPM in response to GET_CAPABILITY command. */
 struct ucsi_capability {
@@ -293,6 +294,14 @@ struct ucsi_attention_vdo {
 	u32 vdo;
 } __packed;
 
+/* Data structure filled by PPM in response to GET_CAM_CS command. */
+struct ucsi_cam_cs {
+	u8 cur;
+	u32 status;
+	u8 num_vdos;
+	u32 vdo[2];
+} __packed;
+
 /* Data structure filled by PPM in response to GET_CABLE_PROPERTY command. */
 struct ucsi_cable_property {
 	u16 speed_supported;
@@ -595,6 +604,7 @@ int ucsi_write_message_out_command(struct ucsi *ucsi, u64 command,
 				   void *msg_out, size_t msg_out_size);
 
 void ucsi_altmode_update_active(struct ucsi_connector *con);
+bool ucsi_cam_cs_supported(struct ucsi *ucsi);
 int ucsi_suspend(struct ucsi *ucsi);
 int ucsi_resume(struct ucsi *ucsi);
 

-- 
2.47.3

