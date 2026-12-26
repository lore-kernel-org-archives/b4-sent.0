From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:36 +0200
Subject: [PATCH v2 04/35] usb: typec: altmodes/thunderbolt: set the mux for
 a mode that is already active
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-4-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3505;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=rAmqP6OhIHsss+/iMbjDJc6njsXqPndY9TTOfmWD5vk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SQT17sofAOQ5Hjq6f5Cy17RFkTIrUex+ER1
 lBbGS4O6PuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EkAAKCRCLPIo+Aiko
 1QCWB/0UDB+6I21DGVvgvrD9XqOud8onrvHQGPiEu9+6F/L9Yq6rUDrunDKsMIR3RWYQ4rMjJ74
 HKhP7Wi/Be/+n6jd1HZ0IzhbzBy+1W8UPRz74doaslOejt99wKK5ZWh3w5UbgYGTYzjnmSTQbgL
 vKpnTks+VC9+QcBth3PpOVs1GAtGC0ieNeMO4IKrh/kmM+PngDcgQqMQhsbrrMNy2aKWFtzLBwZ
 S9GffCJBHNjMOMb1uxpvLvcrICvlTBf87Vnz1TTMBqMS0Pu6x3pmuQjTMwMDDk/ETCK0/DrP51O
 wpVdF8hj2mO0ODsBCe9dsZT75MwTtq4P9LvnfHmRoFesr03h
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the PD controller enters alternate modes on its own, the port
driver can mark the partner mode active before typec_thunderbolt is
bound to it, for example while the module is still being loaded. The
driver then tries to enter the mode, but typec_altmode_enter() returns
early for an active mode, so no Enter Mode ACK ever arrives. The mux and
the retimer are only configured on that ACK, so the port stays in USB
mode.

Configure them from the probe path if the mode is already active.

Fixes: 100e25738659 ("usb: typec: Add driver for Thunderbolt 3 Alternate Mode")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/altmodes/thunderbolt.c | 34 ++++++++++++++++++++++----------
 1 file changed, 24 insertions(+), 10 deletions(-)

diff --git a/drivers/usb/typec/altmodes/thunderbolt.c b/drivers/usb/typec/altmodes/thunderbolt.c
index 0fb21c6fac58..2926024a31f1 100644
--- a/drivers/usb/typec/altmodes/thunderbolt.c
+++ b/drivers/usb/typec/altmodes/thunderbolt.c
@@ -19,6 +19,7 @@ enum tbt_state {
 	TBT_STATE_SOP_P_ENTER,
 	TBT_STATE_SOP_PP_ENTER,
 	TBT_STATE_ENTER,
+	TBT_STATE_ENTERED,
 	TBT_STATE_EXIT,
 	TBT_STATE_SOP_PP_EXIT,
 	TBT_STATE_SOP_P_EXIT
@@ -42,6 +43,19 @@ static int tbt_enter_mode(struct tbt_altmode *tbt)
 	return typec_altmode_enter(tbt->alt, &tbt->enter_vdo);
 }
 
+static void tbt_altmode_entered(struct tbt_altmode *tbt)
+{
+	struct typec_thunderbolt_data data = {
+		.device_mode = tbt->alt->vdo,
+		.enter_vdo = tbt->enter_vdo,
+	};
+
+	if (tbt->plug[TYPEC_PLUG_SOP_P])
+		data.cable_mode = tbt->plug[TYPEC_PLUG_SOP_P]->vdo;
+
+	typec_altmode_notify(tbt->alt, TYPEC_STATE_MODAL, &data);
+}
+
 static void tbt_altmode_work(struct work_struct *work)
 {
 	struct tbt_altmode *tbt = container_of(work, struct tbt_altmode, work);
@@ -72,6 +86,10 @@ static void tbt_altmode_work(struct work_struct *work)
 			dev_dbg(&tbt->alt->dev, "failed to enter mode (%d)\n",
 				ret);
 		break;
+	case TBT_STATE_ENTERED:
+		if (tbt->alt->active)
+			tbt_altmode_entered(tbt);
+		break;
 	case TBT_STATE_EXIT:
 		typec_altmode_exit(tbt->alt);
 		break;
@@ -190,7 +208,6 @@ static int tbt_altmode_vdm(struct typec_altmode *alt,
 			   const u32 hdr, const u32 *vdo, int count)
 {
 	struct tbt_altmode *tbt = typec_altmode_get_drvdata(alt);
-	struct typec_thunderbolt_data data;
 	int cmd_type = PD_VDO_CMDT(hdr);
 	int cmd = PD_VDO_CMD(hdr);
 
@@ -206,14 +223,7 @@ static int tbt_altmode_vdm(struct typec_altmode *alt,
 		/* Port altmode is last to enter and first to exit. */
 		switch (cmd) {
 		case CMD_ENTER_MODE:
-			memset(&data, 0, sizeof(data));
-
-			data.device_mode = tbt->alt->vdo;
-			data.enter_vdo = tbt->enter_vdo;
-			if (tbt->plug[TYPEC_PLUG_SOP_P])
-				data.cable_mode = tbt->plug[TYPEC_PLUG_SOP_P]->vdo;
-
-			typec_altmode_notify(alt, TYPEC_STATE_MODAL, &data);
+			tbt_altmode_entered(tbt);
 			break;
 		case CMD_EXIT_MODE:
 			if (tbt->plug[TYPEC_PLUG_SOP_PP])
@@ -290,7 +300,11 @@ static int tbt_altmode_probe(struct typec_altmode *alt)
 
 	typec_altmode_set_ops(alt, &tbt_altmode_ops);
 
-	if (!alt->mode_selection && tbt_ready(alt)) {
+	if (alt->active) {
+		tbt_ready(alt);
+		tbt->state = TBT_STATE_ENTERED;
+		schedule_work(&tbt->work);
+	} else if (!alt->mode_selection && tbt_ready(alt)) {
 		if (tbt->plug[TYPEC_PLUG_SOP_P])
 			tbt->state = TBT_STATE_SOP_P_ENTER;
 		else if (tbt->plug[TYPEC_PLUG_SOP_PP])

-- 
2.47.3

