From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:49 +0200
Subject: [PATCH v2 17/35] usb: typec: ucsi: displayport: follow the PPM
 entering and exiting the mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-17-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=5034;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=uHEn5AjmIejf1ydUh4gB8vq4ZkkOfE0WHgYbRIJ9Xcg=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7b+kZkGe7t1e5V262deWBkd/aYqO2tCqYnblSK50s5jl
 43FU3o6GY1ZGBi5GGTFFFl8ClqmxmxKDvuwY2o9zCBWJpApDFycAjARx372/wHlmUESb6y8pzX9
 ZvJsfPhqQ2zm0/SyBIkmgYvGy5uufrDlNRbrWX3f+JLw53P7Vm6xylJ61nVTYreRWkrDlVd26c1
 y7HNu7Zm04NXUmeznqxa37ml4v/yW289Gu9h3H5dWWd69s/VOcy4/l1veiqc8fWfzmHYXzrELDF
 62ZNWckNP5bcZzeRncYyZUrs/g+S+mf3bFHJvIW1UdnmZ5h51vL+yatPRwnEDI9JD6bS/idB4sP
 JtoxWe6RdvIifm5Es+GSQmlttqmDVIfj3zruvbljWCSKrvmQVmWBsZ2l7Sj5t6nd/1pXpHH/JVP
 iV/n7Okr7KfVPesTwkqj/8zJE9nJpHG47GK2qdAni4sVAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A PPM without alternate mode override enters and exits the DisplayPort
mode on its own. The core marks the partner mode active or inactive on
the CAM change, but the DisplayPort alternate mode driver is not told:
after an exit it keeps the configuration and the HPD state, and when
the PPM enters the mode again nothing lets the driver configure it,
unless the Attention arrives after the CAM change.

Tell the port alternate mode when the PPM enters or exits the partner
mode. Acknowledge the exit to the driver, and pass the last reported
status once the PPM has entered the mode, so that the driver configures
it.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/displayport.c | 42 ++++++++++++++++++++++++++++++++++++
 drivers/usb/typec/ucsi/ucsi.c        | 27 ++++++++++++++++++++---
 drivers/usb/typec/ucsi/ucsi.h        |  4 ++++
 3 files changed, 70 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/ucsi/displayport.c b/drivers/usb/typec/ucsi/displayport.c
index 330373bd3cc7..79f4408fedd1 100644
--- a/drivers/usb/typec/ucsi/displayport.c
+++ b/drivers/usb/typec/ucsi/displayport.c
@@ -445,6 +445,48 @@ void ucsi_displayport_remove_partner(struct typec_altmode *alt)
 			FIELD_PREP(GENMASK(23, 16), dp->pin_assignments);
 }
 
+/* Called with the connector lock held */
+void ucsi_displayport_ppm_update(struct typec_altmode *alt, bool active)
+{
+	struct ucsi_dp *dp;
+	int svdm_version;
+
+	dp = typec_altmode_get_drvdata(alt);
+	if (!dp || dp->override)
+		return;
+
+	if (active) {
+		if (!dp->initialized && dp->status_valid && !dp->attention_pending) {
+			dp->attention_pending = true;
+			schedule_work(&dp->work);
+		}
+		return;
+	}
+
+	if (!dp->initialized)
+		return;
+
+	svdm_version = typec_altmode_get_svdm_version(alt);
+	if (svdm_version < 0)
+		return;
+
+	dp->data.conf = 0;
+	dp->data.status = 0;
+	dp->initialized = false;
+	dp->status_valid = false;
+	dp->enter_deferred = false;
+	dp->attention_pending = false;
+	dp->attention_sent = false;
+
+	dp->header = VDO(USB_TYPEC_DP_SID, 1, svdm_version, CMD_EXIT_MODE);
+	dp->header |= VDO_OPOS(USB_TYPEC_DP_MODE);
+	dp->header |= VDO_CMDT(CMDT_RSP_ACK);
+	dp->vdo_data = NULL;
+	dp->vdo_size = 1;
+
+	schedule_work(&dp->work);
+}
+
 /* Called with the connector lock held */
 void ucsi_displayport_attention(struct typec_altmode *alt, u32 status)
 {
diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index f1b1ca5fd448..565dc3886ac2 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -352,6 +352,22 @@ static int ucsi_partner_task(struct ucsi_connector *con,
 
 /* -------------------------------------------------------------------------- */
 
+static bool ucsi_altmode_is_displayport(const struct typec_altmode *alt)
+{
+	return alt->svid == USB_TYPEC_DP_SID ||
+	       (alt->svid == USB_TYPEC_NVIDIA_VLINK_SID &&
+		alt->vdo != USB_TYPEC_NVIDIA_VLINK_DBG_VDO);
+}
+
+/* The PPM has entered or exited a partner alternate mode */
+static void ucsi_altmode_ppm_update(struct typec_altmode *alt)
+{
+	struct typec_altmode *port = (void *)typec_altmode_get_partner(alt);
+
+	if (port && ucsi_altmode_is_displayport(alt))
+		ucsi_displayport_ppm_update(port, alt->active);
+}
+
 void ucsi_altmode_update_active(struct ucsi_connector *con)
 {
 	const struct typec_altmode *altmode = NULL;
@@ -375,9 +391,14 @@ void ucsi_altmode_update_active(struct ucsi_connector *con)
 	if (cur < UCSI_MAX_ALTMODES)
 		altmode = typec_altmode_get_partner(con->port_altmode[cur]);
 
-	for (i = 0; con->partner_altmode[i]; i++)
-		typec_altmode_update_active(con->partner_altmode[i],
-					    con->partner_altmode[i] == altmode);
+	for (i = 0; con->partner_altmode[i]; i++) {
+		struct typec_altmode *alt = con->partner_altmode[i];
+		bool active = alt->active;
+
+		typec_altmode_update_active(alt, alt == altmode);
+		if (alt->active != active)
+			ucsi_altmode_ppm_update(alt);
+	}
 
 	if (altmode)
 		svid = altmode->svid;
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index 2526572915df..cceb7397ad14 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -632,6 +632,7 @@ ucsi_register_displayport(struct ucsi_connector *con,
 void ucsi_displayport_remove_partner(struct typec_altmode *adev);
 
 void ucsi_displayport_attention(struct typec_altmode *alt, u32 status);
+void ucsi_displayport_ppm_update(struct typec_altmode *alt, bool active);
 
 #else
 static inline struct typec_altmode *
@@ -647,6 +648,9 @@ ucsi_displayport_remove_partner(struct typec_altmode *adev) { }
 
 static inline void
 ucsi_displayport_attention(struct typec_altmode *alt, u32 status) { }
+
+static inline void
+ucsi_displayport_ppm_update(struct typec_altmode *alt, bool active) { }
 #endif /* CONFIG_TYPEC_DP_ALTMODE */
 
 #if IS_ENABLED(CONFIG_TYPEC_TBT_ALTMODE)

-- 
2.47.3

