From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:02 +0200
Subject: [PATCH v2 30/35] usb: typec: ucsi: read the cable again on a
 Supported CAM change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-30-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4619;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=WuuYTeyJFng/VCGpC/3GyGKGdHNEV1tamF/II6OZYgM=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7b+kUVt/qdKuHKs3WzjimOM16lF3jJrvO4mmnDWUr3uy
 Xzz1RadjMYsDIxcDLJiiiw+BS1TYzYlh33YMbUeZhArE8gUBi5OAZiIJiP7/yJxB5cLHutem6pP
 FfaJSWiSrj/duvzp+zdt/4JUrznY7kzUS/z8MVGe/aDQo0cFrxRVd4XXs+5tO/BQpl9/zvoplu+
 PLpLQfbOcV9FlwvdoZT2vaJ5v0uuyZ/msZqtY8dHRav22dkW/CKbZDIGyzWKsNye2hJhFJLM+n5
 7Lf/z5mqL13wt03GbLrSzuz3/JxPmquin2n2H2uy3nguef5453jNP0k1qU27HsSIK7ZV/OMdeNd
 ytuFhXcP6bAmCTi+kzeJqR2t/W9xyeOCVl9kuj9c0ozqGD1lkvbPSrKj99Vrrlww2L/8bC9TKyc
 17mnVggbKgYyXdmecr5B3+ke/8FYtXlnnkeICLi5SW0HAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cable is read once, a second after the connection. A glue driver
emulating the cable details may only learn them later: the PMIC GLINK
firmware reports the cable speed and type only when it enters the
Thunderbolt mode or USB4. By then the cable has been registered without
them, and the Thunderbolt mode and USB4 get configured for a passive cable
at the lowest speed.

The cable plug modes are among the supported alternate modes. Read the
cable properties again on a Supported CAM change and register the cable
again if they have changed, before the partner modes that may depend on
it. Check the cable right away when the partner turns out to be a USB4
one as well, so the port is configured for USB4 without waiting for the
delayed cable check.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c | 42 +++++++++++++++++++++++++++++++++++-------
 drivers/usb/typec/ucsi/ucsi.h |  2 ++
 2 files changed, 37 insertions(+), 7 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index 1351d5a1874f..3a1d646df891 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -1086,10 +1086,15 @@ static int ucsi_get_cable_identity(struct ucsi_connector *con)
 	return ret;
 }
 
+static int ucsi_check_cable(struct ucsi_connector *con);
+
 static int ucsi_check_altmodes(struct ucsi_connector *con)
 {
 	int ret, num_partner_am;
 
+	if (con->ucsi->cap.features & UCSI_CAP_CABLE_DETAILS)
+		ucsi_check_cable(con);
+
 	ret = ucsi_register_altmodes(con, UCSI_RECIPIENT_SOP);
 	if (ret && ret != -ETIMEDOUT)
 		dev_err(con->ucsi->dev,
@@ -1199,7 +1204,7 @@ static void ucsi_unregister_plug(struct ucsi_connector *con)
 
 static int ucsi_register_cable(struct ucsi_connector *con)
 {
-	struct ucsi_cable_property cable_prop;
+	struct ucsi_cable_property cable_prop = {};
 	struct typec_cable *cable;
 	struct typec_cable_desc desc = {};
 	u64 command;
@@ -1243,9 +1248,24 @@ static int ucsi_register_cable(struct ucsi_connector *con)
 	}
 
 	con->cable = cable;
+	con->cable_prop = cable_prop;
 	return 0;
 }
 
+static bool ucsi_cable_changed(struct ucsi_connector *con)
+{
+	struct ucsi_cable_property cable_prop = {};
+	u64 command;
+	int ret;
+
+	command = UCSI_GET_CABLE_PROPERTY | UCSI_CONNECTOR_NUMBER(con->num);
+	ret = ucsi_send_command(con->ucsi, command, &cable_prop, sizeof(cable_prop));
+	if (ret < 0)
+		return false;
+
+	return memcmp(&cable_prop, &con->cable_prop, sizeof(cable_prop));
+}
+
 static void ucsi_unregister_cable(struct ucsi_connector *con)
 {
 	if (!con->cable)
@@ -1254,6 +1274,7 @@ static void ucsi_unregister_cable(struct ucsi_connector *con)
 	ucsi_unregister_plug(con);
 	typec_unregister_cable(con->cable);
 	memset(&con->cable_identity, 0, sizeof(con->cable_identity));
+	memset(&con->cable_prop, 0, sizeof(con->cable_prop));
 	con->cable = NULL;
 }
 
@@ -1510,11 +1531,13 @@ static void ucsi_partner_change(struct ucsi_connector *con)
 			typec_set_mode(con->port, TYPEC_MODE_AUDIO);
 			break;
 		default:
-			if (ucsi_partner_usb4(con))
-				ucsi_enter_usb4(con);
-			else if (UCSI_CONSTAT(con, PARTNER_FLAG_USB) &&
-				 !UCSI_CONSTAT(con, PARTNER_FLAG_ALT_MODE))
+			if (ucsi_partner_usb4(con)) {
+				if (con->ucsi->cap.features & UCSI_CAP_CABLE_DETAILS)
+					ucsi_check_cable(con);
+			} else if (UCSI_CONSTAT(con, PARTNER_FLAG_USB) &&
+				   !UCSI_CONSTAT(con, PARTNER_FLAG_ALT_MODE)) {
 				typec_set_mode(con->port, TYPEC_STATE_USB);
+			}
 		}
 
 		if (ucsi_partner_usb4(con) && con->partner)
@@ -1563,8 +1586,12 @@ static int ucsi_check_cable(struct ucsi_connector *con)
 {
 	int ret, num_plug_am;
 
-	if (con->cable)
-		return 0;
+	if (con->cable) {
+		if (!ucsi_cable_changed(con))
+			goto out;
+
+		ucsi_unregister_cable(con);
+	}
 
 	ret = ucsi_register_cable(con);
 	if (ret < 0)
@@ -1593,6 +1620,7 @@ static int ucsi_check_cable(struct ucsi_connector *con)
 		}
 	}
 
+out:
 	if (UCSI_CONSTAT(con, CONNECTED) && ucsi_partner_usb4(con))
 		ucsi_enter_usb4(con);
 
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index 0236819e85b1..46a38ebd0c3e 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -598,6 +598,8 @@ struct ucsi_connector {
 	/* USB PD identity */
 	struct usb_pd_identity partner_identity;
 	struct usb_pd_identity cable_identity;
+
+	struct ucsi_cable_property cable_prop;
 };
 
 int ucsi_send_command(struct ucsi *ucsi, u64 command,

-- 
2.47.3

