From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:46 +0200
Subject: [PATCH v2 14/35] usb: typec: altmodes/displayport: reconfigure
 when the pin assignment goes away
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-14-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=4584;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=i/SqTBzejtQBM8s25oB7myDUH6kAC1REXplvJwAvDWs=;
 b=kA0DAAoBizyKPgIpKNUByyZiAGsvxJej1lE9tB1BOyBnDJagCKRBmtWTnSL67ldnbAUTNV74b
 IkBMwQAAQoAHRYhBExwhJVcsmNW8LiVf4s8ij4CKSjVBQJrL8SXAAoJEIs8ij4CKSjVjwEIAI2u
 pUd3UcV/BqWVSzaTOguDk1dbiXiJzvWGpsYCyaujZjgllT/fBnDcEwqOSHXjF6mAIfB4pfUcz0y
 sQCZrv/bFEreAuZdhfyH6h8u+DijJouzk403bwHPC6Il/vTh/pMeNr6z55PdWejF/7axxLFsq3l
 P3D+LOFYYLti28z4Z0BmFkCoJFODAZ7391Hhn4nLrE5jDuo/9DK4kl3wwJkH91pq+Cq/JAiGjzQ
 Rl1p0TZTHeCuJ/8QSr5tB35WbA/3BhffMh0K6ekfuC5YQo7Mo9FH2fvvyw+ZN/o7cph8AcuYAtO
 jgwkWTAv7OeG6CCDGH0z+rmTa348i0tMZaraJ2o=
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The pin assignment is only selected when the mode is configured for the
first time or when the connection changes. If the port can no longer
use the configured pin assignment, as with a PPM switching the pin
assignment on its own, a following Attention only updates the HPD
state and the connector stays configured for the old pin assignment.

Select the pin assignment again when the configured one is no longer
supported by both the port and the partner.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/altmodes/displayport.c | 58 ++++++++++++++++++++++++--------
 1 file changed, 44 insertions(+), 14 deletions(-)

diff --git a/drivers/usb/typec/altmodes/displayport.c b/drivers/usb/typec/altmodes/displayport.c
index 0e05df9424ec..0dee4faf5d63 100644
--- a/drivers/usb/typec/altmodes/displayport.c
+++ b/drivers/usb/typec/altmodes/displayport.c
@@ -96,9 +96,37 @@ static int dp_altmode_notify(struct dp_altmode *dp)
 	return typec_altmode_notify(dp->alt, conf, &dp->data);
 }
 
-static int dp_altmode_configure(struct dp_altmode *dp, u8 con)
+/* The pin assignments the port, the partner and the cable all support */
+static u8 dp_altmode_pin_assignments(struct dp_altmode *dp, u8 con)
 {
 	u8 pin_assign = 0;
+
+	switch (con) {
+	case DP_STATUS_CON_DFP_D:
+		pin_assign = DP_CAP_UFP_D_PIN_ASSIGN(dp->alt->vdo) &
+			     DP_CAP_DFP_D_PIN_ASSIGN(dp->port->vdo);
+		/* Account for active cable capabilities */
+		if (dp->plug_prime)
+			pin_assign &= DP_CAP_DFP_D_PIN_ASSIGN(dp->plug_prime->vdo);
+		break;
+	case DP_STATUS_CON_UFP_D:
+	case DP_STATUS_CON_BOTH: /* NOTE: First acting as DP source */
+		pin_assign = DP_CAP_PIN_ASSIGN_UFP_D(dp->alt->vdo) &
+				 DP_CAP_PIN_ASSIGN_DFP_D(dp->port->vdo);
+		/* Account for active cable capabilities */
+		if (dp->plug_prime)
+			pin_assign &= DP_CAP_UFP_D_PIN_ASSIGN(dp->plug_prime->vdo);
+		break;
+	default:
+		break;
+	}
+
+	return pin_assign;
+}
+
+static int dp_altmode_configure(struct dp_altmode *dp, u8 con)
+{
+	u8 pin_assign;
 	u32 conf;
 	u32 signal;
 
@@ -114,25 +142,17 @@ static int dp_altmode_configure(struct dp_altmode *dp, u8 con)
 		return 0;
 	case DP_STATUS_CON_DFP_D:
 		conf |= DP_CONF_UFP_U_AS_DFP_D;
-		pin_assign = DP_CAP_UFP_D_PIN_ASSIGN(dp->alt->vdo) &
-			     DP_CAP_DFP_D_PIN_ASSIGN(dp->port->vdo);
-		/* Account for active cable capabilities */
-		if (dp->plug_prime)
-			pin_assign &= DP_CAP_DFP_D_PIN_ASSIGN(dp->plug_prime->vdo);
 		break;
 	case DP_STATUS_CON_UFP_D:
 	case DP_STATUS_CON_BOTH: /* NOTE: First acting as DP source */
 		conf |= DP_CONF_UFP_U_AS_UFP_D;
-		pin_assign = DP_CAP_PIN_ASSIGN_UFP_D(dp->alt->vdo) &
-				 DP_CAP_PIN_ASSIGN_DFP_D(dp->port->vdo);
-		/* Account for active cable capabilities */
-		if (dp->plug_prime)
-			pin_assign &= DP_CAP_UFP_D_PIN_ASSIGN(dp->plug_prime->vdo);
 		break;
 	default:
 		break;
 	}
 
+	pin_assign = dp_altmode_pin_assignments(dp, con);
+
 	/* Determining the initial pin assignment. */
 	if (!DP_CONF_GET_PIN_ASSIGN(dp->data.conf)) {
 		/* Is USB together with DP preferred */
@@ -161,12 +181,18 @@ static int dp_altmode_configure(struct dp_altmode *dp, u8 con)
 
 static int dp_altmode_status_update(struct dp_altmode *dp)
 {
-	bool configured = !!DP_CONF_GET_PIN_ASSIGN(dp->data.conf);
+	u8 pin_assign = DP_CONF_GET_PIN_ASSIGN(dp->data.conf);
+	bool configured = !!pin_assign;
 	bool hpd = !!(dp->data.status & DP_STATUS_HPD_STATE);
 	bool irq_hpd = !!(dp->data.status & DP_STATUS_IRQ_HPD);
 	u8 con = DP_STATUS_CONNECTION(dp->data.status);
+	u32 conf = dp->data.conf;
+	bool pin_gone;
 	int ret = 0;
 
+	pin_gone = configured && con != DP_STATUS_CON_DISABLED &&
+		   !(pin_assign & dp_altmode_pin_assignments(dp, con));
+
 	if (configured && (dp->data.status & DP_STATUS_SWITCH_TO_USB)) {
 		dp->data.conf = 0;
 		dp->data_prime.conf = 0;
@@ -174,9 +200,13 @@ static int dp_altmode_status_update(struct dp_altmode *dp)
 					     DP_STATE_CONFIGURE;
 	} else if (dp->data.status & DP_STATUS_EXIT_DP_MODE) {
 		dp->state = DP_STATE_EXIT;
-	} else if (!(con & DP_CONF_CURRENTLY(dp->data.conf))) {
+	} else if (!(con & DP_CONF_CURRENTLY(dp->data.conf)) || pin_gone) {
+		if (pin_gone)
+			dp->data.conf &= ~DP_CONF_PIN_ASSIGNEMENT_MASK;
 		ret = dp_altmode_configure(dp, con);
-		if (!ret) {
+		if (ret) {
+			dp->data.conf = conf;
+		} else {
 			dp->state = dp->plug_prime ? DP_STATE_CONFIGURE_PRIME :
 						     DP_STATE_CONFIGURE;
 			if (dp->hpd != hpd) {

-- 
2.47.3

