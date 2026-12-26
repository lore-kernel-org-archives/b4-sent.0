From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:52 +0200
Subject: [PATCH v2 20/35] usb: typec: ucsi: thunderbolt: acknowledge a mode
 entered by the PPM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-20-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2621;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=M3Ihl2Zh9zFkKW5zV13La9kcHXqMjLooddKHzX0+XEc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SbzjpxNy6Sor5jAG23v88LfdY3++NCdqBxU
 X1vXe9ECnCJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EmwAKCRCLPIo+Aiko
 1bb1CACI+8Oa+bd4P0fuuEpTZJt0zn59FRzYZPMjMpAzouKZX5l5oDbEQsAnQAX8Tz0jOHkFjTb
 QZaDrf9s0lZdResV1V5Hu3UZc3ckWPyJcFwSvUDjKwHRqonGSa0VQNiKNyC8I0THle0wVCM8vxZ
 htkNjWKctEn2WkW4UUwX0+/zZlgvgY7c/U9PoLNYaDqMd0QgHpHds4jYAii2Yti0AakrmbJ6sqs
 69bJY9ALnZpwjox+P5ut/JwKpSqzX8gwgAmS9crLlRXhlNhIcnaDfWFKVdKpwz8kfqwLheTQID5
 sSxXdnxYAei0G3KhhqzvRFVXL/I+ms7lJsPX9mnoRytVMOcL
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the PPM has already entered Thunderbolt mode, the Enter request from
the alternate mode driver returns without a response. The driver then
never sees the Enter Mode ACK, so it never configures the mux and the
retimer for the Thunderbolt connection.

The mode being entered is the requested one, so acknowledge it.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/thunderbolt.c | 44 ++++++++++++++++++++----------------
 1 file changed, 24 insertions(+), 20 deletions(-)

diff --git a/drivers/usb/typec/ucsi/thunderbolt.c b/drivers/usb/typec/ucsi/thunderbolt.c
index 6641d536197c..a419a9a4b640 100644
--- a/drivers/usb/typec/ucsi/thunderbolt.c
+++ b/drivers/usb/typec/ucsi/thunderbolt.c
@@ -43,11 +43,26 @@ static void ucsi_thunderbolt_work(struct work_struct *work)
 	tbt->header = 0;
 }
 
+static int ucsi_thunderbolt_ack(struct ucsi_tbt *tbt, int cmd)
+{
+	int svdm_version;
+
+	svdm_version = typec_altmode_get_svdm_version(tbt->alt);
+	if (svdm_version < 0)
+		return svdm_version;
+
+	tbt->header = VDO(USB_TYPEC_TBT_SID, 1, svdm_version, cmd);
+	tbt->header |= VDO_OPOS(TYPEC_TBT_MODE);
+	tbt->header |= VDO_CMDT(CMDT_RSP_ACK);
+
+	schedule_work(&tbt->work);
+
+	return 0;
+}
+
 static int ucsi_thunderbolt_set_altmode(struct ucsi_tbt *tbt,
 					bool enter, u32 vdo)
 {
-	int svdm_version;
-	int cmd;
 	int ret;
 	u64 command = UCSI_SET_NEW_CAM |
 		      UCSI_CONNECTOR_NUMBER(tbt->con->num) |
@@ -61,21 +76,7 @@ static int ucsi_thunderbolt_set_altmode(struct ucsi_tbt *tbt,
 	if (ret < 0)
 		return ret;
 
-	svdm_version = typec_altmode_get_svdm_version(tbt->alt);
-	if (svdm_version < 0)
-		return svdm_version;
-
-	if (enter)
-		cmd = CMD_ENTER_MODE;
-	else
-		cmd = CMD_EXIT_MODE;
-	tbt->header = VDO(USB_TYPEC_TBT_SID, 1, svdm_version, cmd);
-	tbt->header |= VDO_OPOS(TYPEC_TBT_MODE);
-	tbt->header |= VDO_CMDT(CMDT_RSP_ACK);
-
-	schedule_work(&tbt->work);
-
-	return 0;
+	return ucsi_thunderbolt_ack(tbt, enter ? CMD_ENTER_MODE : CMD_EXIT_MODE);
 }
 
 static int ucsi_thunderbolt_enter(struct typec_altmode *alt, u32 *vdo)
@@ -98,10 +99,13 @@ static int ucsi_thunderbolt_enter(struct typec_altmode *alt, u32 *vdo)
 	}
 
 	if (cur != 0xff) {
-		if (cur >= UCSI_MAX_ALTMODES || con->port_altmode[cur] != alt)
+		if (cur >= UCSI_MAX_ALTMODES || con->port_altmode[cur] != alt) {
 			ret = -EBUSY;
-		else
-			ret = 0;
+			goto err_unlock;
+		}
+
+		ret = ucsi_thunderbolt_ack(tbt, CMD_ENTER_MODE);
+		ucsi_altmode_update_active(con);
 		goto err_unlock;
 	}
 

-- 
2.47.3

