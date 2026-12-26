From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:55 +0200
Subject: [PATCH v2 23/35] usb: typec: ucsi: thunderbolt: follow the PPM
 entering and exiting the mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-23-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=6160;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=Odf2pakX+NVEpiUMG8qY8Fz3ESPZlvOzcNRogwiO0dk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SdTbJq6R7u8UBmb2ETJSOD+p15dYBlGs3Sa
 I6mQOxSt1qJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EnQAKCRCLPIo+Aiko
 1TSJB/4zN7WOstMlWczkM7PES2TflR5cjLFfoXVO8PmZ3i9MN1GE4eYxl7AEesrJOYTpzyJWpbo
 X6eTCu5eR2m3PrcaklUU4tupkx4afH8iPD1s6BZnDhpOS25PQWSXIE76kT8QIYh1UiSreMe0w95
 kI2hd+Oj57HfTzk7tk2D0s/n4ySDTeM8Nmj5OQprkxARJfHbxiZneN7vhEMIwKDcUN4PAxyzAjf
 bHD+MVdm9DPVPk4y+LYq7a0R+9TrBqiV6XxkWFCxVTe7pxtnKjwa6q3Ke219V9/CLbcV5yhDBPS
 Nt+r5/atTjDVnMbhzq2a3HUyPulRsRHH9vW6yHu59qkXqQwQ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A PPM without alternate mode override enters the Thunderbolt mode on its
own, and the partner mode is usually active by the time the Thunderbolt
alternate mode driver tries to enter it. typec_altmode_enter() then
returns early, the Enter Mode ACK never arrives, and the driver doesn't
configure the mux and the retimer. When the PPM exits the mode and
enters it again while the partner stays connected, the driver isn't
told either.

Acknowledge the entry and the exit to the driver when the PPM enters or
exits the mode. The driver refuses an ACK while it is busy with its own
transition, retry until it takes it.

If the driver isn't bound yet there is nobody to acknowledge to. It checks
whether the mode is active when it gets bound.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/thunderbolt.c | 58 +++++++++++++++++++++++++++++++++++-
 drivers/usb/typec/ucsi/ucsi.c        |  7 ++++-
 drivers/usb/typec/ucsi/ucsi.h        |  4 +++
 3 files changed, 67 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/typec/ucsi/thunderbolt.c b/drivers/usb/typec/ucsi/thunderbolt.c
index 470e210c86b2..3976f651929f 100644
--- a/drivers/usb/typec/ucsi/thunderbolt.c
+++ b/drivers/usb/typec/ucsi/thunderbolt.c
@@ -26,6 +26,9 @@
  * @cam: An offset into the list of alternate modes supported by the PPM
  * @header: VDO header
  * @sop: Cable plug the VDO is for, negative for the partner
+ * @ppm_work: Work acknowledging the PPM entering or exiting the mode
+ * @ppm_cmd: The command @ppm_work acknowledges
+ * @entered: The mode entry has been acknowledged to the alternate mode driver
  */
 struct ucsi_tbt {
 	struct ucsi_connector *con;
@@ -35,6 +38,9 @@ struct ucsi_tbt {
 	int cam;
 	u32 header;
 	int sop;
+	struct delayed_work ppm_work;
+	int ppm_cmd;
+	bool entered;
 };
 
 static void ucsi_thunderbolt_work(struct work_struct *work)
@@ -120,6 +126,7 @@ static int ucsi_thunderbolt_enter(struct typec_altmode *alt, u32 *vdo)
 		}
 
 		ret = ucsi_thunderbolt_ack(tbt, CMD_ENTER_MODE);
+		tbt->entered = !ret;
 		ucsi_altmode_update_active(con);
 		goto err_unlock;
 	}
@@ -195,6 +202,51 @@ static int ucsi_thunderbolt_vdm(struct typec_altmode *alt,
 	return 0;
 }
 
+static void ucsi_thunderbolt_ppm_work(struct work_struct *work)
+{
+	struct ucsi_tbt *tbt = container_of(work, struct ucsi_tbt, ppm_work.work);
+	int svdm_version;
+	u32 header;
+	int ret;
+
+	svdm_version = typec_altmode_get_svdm_version(tbt->alt);
+	if (svdm_version < 0)
+		return;
+
+	header = VDO(USB_TYPEC_TBT_SID, 1, svdm_version, tbt->ppm_cmd);
+	header |= VDO_OPOS(TYPEC_TBT_MODE);
+	header |= VDO_CMDT(CMDT_RSP_ACK);
+
+	ret = typec_altmode_vdm(tbt->alt, header, NULL, 0);
+	/* The driver is in the middle of its own mode transition */
+	if (ret == -EBUSY)
+		schedule_delayed_work(&tbt->ppm_work, msecs_to_jiffies(10));
+	/* Without a driver there is nobody to tell, it checks the mode once bound */
+	else if (ret && ret != -EOPNOTSUPP)
+		dev_err(&tbt->alt->dev, "VDM 0x%x failed\n", header);
+}
+
+/*
+ * The driver never enters a mode entered by the PPM, acknowledge the entry and
+ * the exit to it instead. Called with the connector lock held.
+ */
+void ucsi_thunderbolt_ppm_update(struct typec_altmode *alt, bool active)
+{
+	struct ucsi_tbt *tbt = typec_altmode_get_drvdata(alt);
+
+	if (!tbt || tbt->override || tbt->entered == active)
+		return;
+
+	tbt->entered = active;
+
+	/* The driver hasn't seen the opposite transition yet */
+	if (cancel_delayed_work(&tbt->ppm_work))
+		return;
+
+	tbt->ppm_cmd = active ? CMD_ENTER_MODE : CMD_EXIT_MODE;
+	schedule_delayed_work(&tbt->ppm_work, 0);
+}
+
 static const struct typec_altmode_ops ucsi_thunderbolt_ops = {
 	.enter = ucsi_thunderbolt_enter,
 	.exit = ucsi_thunderbolt_exit,
@@ -260,6 +312,7 @@ struct typec_altmode *ucsi_register_thunderbolt(struct ucsi_connector *con,
 	tbt->con = con;
 	tbt->alt = alt;
 	INIT_WORK(&tbt->work, ucsi_thunderbolt_work);
+	INIT_DELAYED_WORK(&tbt->ppm_work, ucsi_thunderbolt_ppm_work);
 	typec_altmode_set_drvdata(alt, tbt);
 	typec_altmode_set_ops(alt, &ucsi_thunderbolt_ops);
 	alt->cable_ops = &ucsi_thunderbolt_cable_ops;
@@ -273,7 +326,10 @@ void ucsi_thunderbolt_remove_partner(struct typec_altmode *alt)
 
 	if (alt) {
 		tbt = typec_altmode_get_drvdata(alt);
-		if (tbt)
+		if (tbt) {
 			cancel_work_sync(&tbt->work);
+			cancel_delayed_work_sync(&tbt->ppm_work);
+			tbt->entered = false;
+		}
 	}
 }
diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index 801611296a65..a2e13d7a375b 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -364,8 +364,13 @@ static void ucsi_altmode_ppm_update(struct typec_altmode *alt)
 {
 	struct typec_altmode *port = (void *)typec_altmode_get_partner(alt);
 
-	if (port && ucsi_altmode_is_displayport(alt))
+	if (!port)
+		return;
+
+	if (ucsi_altmode_is_displayport(alt))
 		ucsi_displayport_ppm_update(port, alt->active);
+	else if (alt->svid == USB_TYPEC_TBT_SID)
+		ucsi_thunderbolt_ppm_update(port, alt->active);
 }
 
 void ucsi_altmode_update_active(struct ucsi_connector *con)
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index cceb7397ad14..ca89d67d26b1 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -660,6 +660,7 @@ ucsi_register_thunderbolt(struct ucsi_connector *con,
 			  struct typec_altmode_desc *desc);
 
 void ucsi_thunderbolt_remove_partner(struct typec_altmode *adev);
+void ucsi_thunderbolt_ppm_update(struct typec_altmode *alt, bool active);
 #else
 static inline struct typec_altmode *
 ucsi_register_thunderbolt(struct ucsi_connector *con,
@@ -671,6 +672,9 @@ ucsi_register_thunderbolt(struct ucsi_connector *con,
 
 static inline void
 ucsi_thunderbolt_remove_partner(struct typec_altmode *adev) { }
+
+static inline void
+ucsi_thunderbolt_ppm_update(struct typec_altmode *alt, bool active) { }
 #endif /* CONFIG_TYPEC_TBT_ALTMODE */
 
 #ifdef CONFIG_DEBUG_FS

-- 
2.47.3

