From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:53 +0200
Subject: [PATCH v2 21/35] usb: typec: ucsi: thunderbolt: acknowledge the
 cable plug modes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-21-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4344;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=qGwQv8NPZDpEzQ5sayvDkrpgW291uGvpOgUFl6XDK9c=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8ScPEZ5nTnzxlbRAlwo41rF0QOcHCZn12MIx
 FLMoO0qUzeJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EnAAKCRCLPIo+Aiko
 1dudB/4nAHjMa1vSqpYtfLUsbpuFEb7zz4H8/CHvVkA+K+VbVm2vIfh5mUyKcZqhhkcaa7gFBFh
 cP6iRChKyCNG6aM8jJXfA8hGsjxF244k2IGq7K+bcw0zsH28UeSxMVRMcqOhBJQw4lGp/76bWh+
 626sbLVAli4BoBDge0HNPVCptSqqs10EoBcAIVIKerOMp8b0rTvnaz9bsRSwr0BBcB/3C7UrJnU
 pLccfFtUIdXjbnR9Cd9WthHUNMfOUsf2s7hQTlTmEeWNX0ynl5KvIa1kq6qy0aRb5RSPWW8Q0mw
 BcaWNUCbcYaDIh3V8Tiyq/5vbZUBcZhqjmx8HFPgxTp1HVP3
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Thunderbolt alternate mode driver enters the cable plug modes before
the partner mode. With UCSI this fails with -EOPNOTSUPP, so the driver
drops the cable plugs and doesn't pass the cable mode VDO, which tells
an active cable apart from a passive one, to the mux and the retimer.

The PPM handles the cable plugs together with the port, so acknowledge
Enter Mode and Exit Mode for them.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/thunderbolt.c | 56 ++++++++++++++++++++++++++++++++++--
 1 file changed, 54 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/typec/ucsi/thunderbolt.c b/drivers/usb/typec/ucsi/thunderbolt.c
index a419a9a4b640..212ed421dc13 100644
--- a/drivers/usb/typec/ucsi/thunderbolt.c
+++ b/drivers/usb/typec/ucsi/thunderbolt.c
@@ -24,6 +24,7 @@
  * @work: Work structure
  * @cam: An offset into the list of alternate modes supported by the PPM
  * @header: VDO header
+ * @sop: Cable plug the VDO is for, negative for the partner
  */
 struct ucsi_tbt {
 	struct ucsi_connector *con;
@@ -31,19 +32,25 @@ struct ucsi_tbt {
 	struct work_struct work;
 	int cam;
 	u32 header;
+	int sop;
 };
 
 static void ucsi_thunderbolt_work(struct work_struct *work)
 {
 	struct ucsi_tbt *tbt = container_of(work, struct ucsi_tbt, work);
+	int ret;
 
-	if (typec_altmode_vdm(tbt->alt, tbt->header, NULL, 0))
+	if (tbt->sop >= 0)
+		ret = typec_cable_altmode_vdm(tbt->alt, tbt->sop, tbt->header, NULL, 0);
+	else
+		ret = typec_altmode_vdm(tbt->alt, tbt->header, NULL, 0);
+	if (ret)
 		dev_err(&tbt->alt->dev, "VDM 0x%x failed\n", tbt->header);
 
 	tbt->header = 0;
 }
 
-static int ucsi_thunderbolt_ack(struct ucsi_tbt *tbt, int cmd)
+static int ucsi_thunderbolt_ack_sop(struct ucsi_tbt *tbt, int sop, int cmd)
 {
 	int svdm_version;
 
@@ -54,12 +61,18 @@ static int ucsi_thunderbolt_ack(struct ucsi_tbt *tbt, int cmd)
 	tbt->header = VDO(USB_TYPEC_TBT_SID, 1, svdm_version, cmd);
 	tbt->header |= VDO_OPOS(TYPEC_TBT_MODE);
 	tbt->header |= VDO_CMDT(CMDT_RSP_ACK);
+	tbt->sop = sop;
 
 	schedule_work(&tbt->work);
 
 	return 0;
 }
 
+static int ucsi_thunderbolt_ack(struct ucsi_tbt *tbt, int cmd)
+{
+	return ucsi_thunderbolt_ack_sop(tbt, -1, cmd);
+}
+
 static int ucsi_thunderbolt_set_altmode(struct ucsi_tbt *tbt,
 					bool enter, u32 vdo)
 {
@@ -159,6 +172,7 @@ static int ucsi_thunderbolt_vdm(struct typec_altmode *alt,
 		tbt->header = VDO(USB_TYPEC_TBT_SID, 1, svdm_version, cmd);
 		tbt->header |= VDO_OPOS(TYPEC_TBT_MODE);
 		tbt->header |= VDO_CMDT(CMDT_RSP_ACK);
+		tbt->sop = -1;
 
 		schedule_work(&tbt->work);
 		break;
@@ -177,6 +191,43 @@ static const struct typec_altmode_ops ucsi_thunderbolt_ops = {
 	.vdm = ucsi_thunderbolt_vdm,
 };
 
+/*
+ * The PPM enters and exits the cable plug modes together with the port, the
+ * alternate mode driver only needs to see them acknowledged.
+ */
+static int ucsi_thunderbolt_cable_ack(struct typec_altmode *alt,
+				      enum typec_plug_index sop, int cmd)
+{
+	struct ucsi_tbt *tbt = typec_altmode_get_drvdata(alt);
+	int ret;
+
+	if (!ucsi_con_mutex_lock(tbt->con))
+		return -ENOTCONN;
+
+	ret = ucsi_thunderbolt_ack_sop(tbt, sop, cmd);
+
+	ucsi_con_mutex_unlock(tbt->con);
+
+	return ret;
+}
+
+static int ucsi_thunderbolt_cable_enter(struct typec_altmode *alt,
+					enum typec_plug_index sop, u32 *vdo)
+{
+	return ucsi_thunderbolt_cable_ack(alt, sop, CMD_ENTER_MODE);
+}
+
+static int ucsi_thunderbolt_cable_exit(struct typec_altmode *alt,
+				       enum typec_plug_index sop)
+{
+	return ucsi_thunderbolt_cable_ack(alt, sop, CMD_EXIT_MODE);
+}
+
+static const struct typec_cable_ops ucsi_thunderbolt_cable_ops = {
+	.enter = ucsi_thunderbolt_cable_enter,
+	.exit = ucsi_thunderbolt_cable_exit,
+};
+
 struct typec_altmode *ucsi_register_thunderbolt(struct ucsi_connector *con,
 						bool override, int offset,
 						struct typec_altmode_desc *desc)
@@ -200,6 +251,7 @@ struct typec_altmode *ucsi_register_thunderbolt(struct ucsi_connector *con,
 	INIT_WORK(&tbt->work, ucsi_thunderbolt_work);
 	typec_altmode_set_drvdata(alt, tbt);
 	typec_altmode_set_ops(alt, &ucsi_thunderbolt_ops);
+	alt->cable_ops = &ucsi_thunderbolt_cable_ops;
 
 	return alt;
 }

-- 
2.47.3

