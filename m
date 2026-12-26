From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:01 +0200
Subject: [PATCH v2 29/35] usb: typec: ucsi: configure the port for USB4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-29-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4321;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=ZFam8GJbkK+ouO9T21pX66i0lHPQjse80EJ4UxVtq2o=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8ShIcGbpZKbs8MqCLitoma5oN9+VUmO9EN++
 Od9WdLpGXqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EoQAKCRCLPIo+Aiko
 1VcTB/4sd8xTe5fCWub37Bjtu/0nqoiVVDuSvyeRyFlrR1C/9IP7xZ1zp0wmTlxkcaCfA4KZvvE
 an1lU3d6+fj6MIpZY0k1pKF6p3yI32If/br/ljY53MgMr3II4uoRlao3FUgr1Ns99UD7H9ySGG+
 9dvck0Lsn1/HKS+0cDq8kh04TIWhwpzs1obaJYmRZNrILPaHdkUO6YqQcoNn1ggF/qiCC/37cjC
 jUZ8wAdG4II4O/qNURLQjMN40He56nuA2UeF05Eef+iDW33ZwREkLwZYHRujlVUsbug8Xa9LR6V
 II+O+MlqBwir/LCYi/wXfrFPKlgV7fjK1oR5KIy+OgYwnX/i
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The core leaves the muxes and the retimers alone for USB4 partners, the
port is configured for USB at most. A glue driver has to configure them
for USB4 itself, which makes it a second owner of the port's muxes.

UCSI doesn't report the Enter_USB Data Object the PPM sent. Build it from
the cable identity or the cable's Thunderbolt mode, defaulting to a
passive Gen2 cable, and configure the port for USB4 with it once the
cable is registered. A PPM without the cable details gives nothing to
describe the cable with, and its glue driver may still configure the
port itself, so leave the port alone for such PPMs.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c | 81 +++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 79 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index d8971d571658..1351d5a1874f 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -6,12 +6,14 @@
  * Author: Heikki Krogerus <heikki.krogerus@linux.intel.com>
  */
 
+#include <linux/bitfield.h>
 #include <linux/completion.h>
 #include <linux/property.h>
 #include <linux/device.h>
 #include <linux/module.h>
 #include <linux/delay.h>
 #include <linux/slab.h>
+#include <linux/usb/pd.h>
 #include <linux/usb/pd_vdo.h>
 #include <linux/usb/typec_dp.h>
 #include <linux/usb/typec_tbt.h>
@@ -1408,6 +1410,76 @@ static void ucsi_unregister_partner(struct ucsi_connector *con)
 	con->partner = NULL;
 }
 
+static u32 ucsi_usb4_cable_eudo(struct ucsi_connector *con)
+{
+	const struct usb_pd_identity *id = &con->cable_identity;
+	u32 speed = EUDO_CABLE_SPEED_USB4_GEN2;
+	u32 type = EUDO_CABLE_TYPE_PASSIVE;
+	int i;
+
+	if (id->id_header) {
+		speed = VDO_TYPEC_CABLE_SPEED(id->vdo[0]);
+		if (PD_IDH_PTYPE(id->id_header) == IDH_PTYPE_ACABLE) {
+			if (VDO_ACABLE2_PHY(id->vdo[1]) == ACAB2_PHY_OPTICAL)
+				type = EUDO_CABLE_TYPE_OPTICAL;
+			else if (VDO_ACABLE2_ACTIVE_ELEMENT(id->vdo[1]) == ACAB2_RETIMER)
+				type = EUDO_CABLE_TYPE_RE_TIMER;
+			else
+				type = EUDO_CABLE_TYPE_RE_DRIVER;
+		}
+		goto out;
+	}
+
+	for (i = 0; i < UCSI_MAX_ALTMODES && con->plug_altmode[i]; i++) {
+		u32 vdo = con->plug_altmode[i]->vdo;
+
+		if (con->plug_altmode[i]->svid != USB_TYPEC_TBT_SID)
+			continue;
+
+		switch (TBT_CABLE_SPEED(vdo)) {
+		case TBT_CABLE_USB3_GEN1:
+			speed = EUDO_CABLE_SPEED_USB3_GEN1;
+			break;
+		case TBT_CABLE_10_AND_20GBPS:
+			speed = EUDO_CABLE_SPEED_USB4_GEN3;
+			break;
+		}
+
+		if (vdo & TBT_CABLE_OPTICAL)
+			type = EUDO_CABLE_TYPE_OPTICAL;
+		else if (vdo & TBT_CABLE_RETIMER)
+			type = EUDO_CABLE_TYPE_RE_TIMER;
+		else if (vdo & TBT_CABLE_ACTIVE_PASSIVE)
+			type = EUDO_CABLE_TYPE_RE_DRIVER;
+		break;
+	}
+
+out:
+	return FIELD_PREP(EUDO_CABLE_SPEED_MASK, speed) |
+	       FIELD_PREP(EUDO_CABLE_TYPE_MASK, type);
+}
+
+/*
+ * UCSI doesn't report the Enter_USB Data Object used by the PPM, describe it
+ * with the cable details known to the OPM.
+ */
+static void ucsi_enter_usb4(struct ucsi_connector *con)
+{
+	struct enter_usb_data data = {};
+	int ret;
+
+	if (!con->cable)
+		return;
+
+	data.eudo = FIELD_PREP(EUDO_USB_MODE_MASK, EUDO_USB_MODE_USB4) |
+		    ucsi_usb4_cable_eudo(con);
+
+	ret = typec_enter_usb(con->port, &data);
+	if (ret)
+		dev_err(con->ucsi->dev, "con%d: failed to enter USB4 (%d)\n",
+			con->num, ret);
+}
+
 static void ucsi_partner_change(struct ucsi_connector *con)
 {
 	enum usb_role u_role = USB_ROLE_NONE;
@@ -1438,8 +1510,10 @@ static void ucsi_partner_change(struct ucsi_connector *con)
 			typec_set_mode(con->port, TYPEC_MODE_AUDIO);
 			break;
 		default:
-			if (UCSI_CONSTAT(con, PARTNER_FLAG_USB) &&
-			    !UCSI_CONSTAT(con, PARTNER_FLAG_ALT_MODE))
+			if (ucsi_partner_usb4(con))
+				ucsi_enter_usb4(con);
+			else if (UCSI_CONSTAT(con, PARTNER_FLAG_USB) &&
+				 !UCSI_CONSTAT(con, PARTNER_FLAG_ALT_MODE))
 				typec_set_mode(con->port, TYPEC_STATE_USB);
 		}
 
@@ -1519,6 +1593,9 @@ static int ucsi_check_cable(struct ucsi_connector *con)
 		}
 	}
 
+	if (UCSI_CONSTAT(con, CONNECTED) && ucsi_partner_usb4(con))
+		ucsi_enter_usb4(con);
+
 	return 0;
 }
 

-- 
2.47.3

