From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:50 +0200
Subject: [PATCH v2 18/35] usb: typec: ucsi: register partner alternate
 modes reported later
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-18-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2327;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=g5x1JBwViWpzS7g5UaAFbiH7qbLQLeSGHRt+/e3JzIk=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SaNEWtV1dufDEqWndKSG4Sjnm6gV3iWS0IG
 SAQxI8i2hyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EmgAKCRCLPIo+Aiko
 1TAMB/9srZEaOuy77T0dQF9EBJCdqBN5PRZUqfxGttuWXseDOc2+0GSTo0PNMwEaMd/MGhbyeIE
 BFQfTot9/t3IsimPK3WC0W5jXxQugK1/YLXa+Hm/aFcTJ3/DEKwdfr9Bfi36vOr6pNwUmIBP81Z
 /RSdWOHcALnmqpKvrxav7VaD6viOy+nVT015BgykCMGDS41JkWjSzqZn/VFeop2gRqoPFm8sGq+
 ItLfNS9y3XoN1sSbyeaFRgeWBt30ezsDKa8TzL7Y6bYchh7hefN0Yn5PoXF4bS7v6im6Khekvbu
 GRcv70t5FTrHlWhz5QTwy39L7HgR4H9uRbYL44jLOirUZ+Qf
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The partner alternate modes are read only until the first one is
registered. A Supported CAM Change means that the list of the
alternate modes supported by the partner has changed, but the modes
the PPM adds to the list afterwards never get registered.

Read the list again on each change and register the modes that are not
there yet.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c | 26 +++++++++++++++++++++++---
 1 file changed, 23 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index 565dc3886ac2..2ec6aa207830 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -756,6 +756,19 @@ ucsi_register_altmodes_nvidia(struct ucsi_connector *con, u8 recipient)
 	return 0;
 }
 
+static bool ucsi_altmode_registered(struct typec_altmode **altmodes,
+				    u16 svid, u32 vdo)
+{
+	int i;
+
+	for (i = 0; i < UCSI_MAX_ALTMODES && altmodes[i]; i++) {
+		if (altmodes[i]->svid == svid && altmodes[i]->vdo == vdo)
+			return true;
+	}
+
+	return false;
+}
+
 static int ucsi_register_altmodes(struct ucsi_connector *con, u8 recipient)
 {
 	int max_altmodes = UCSI_MAX_ALTMODES;
@@ -771,11 +784,12 @@ static int ucsi_register_altmodes(struct ucsi_connector *con, u8 recipient)
 	if (!(con->ucsi->cap.features & UCSI_CAP_ALT_MODE_DETAILS))
 		return 0;
 
-	if (recipient == UCSI_RECIPIENT_SOP && con->partner_altmode[0])
-		return 0;
+	if (con->ucsi->ops->update_altmodes) {
+		if (recipient == UCSI_RECIPIENT_SOP && con->partner_altmode[0])
+			return 0;
 
-	if (con->ucsi->ops->update_altmodes)
 		return ucsi_register_altmodes_nvidia(con, recipient);
+	}
 
 	if (recipient == UCSI_RECIPIENT_CON)
 		max_altmodes = con->ucsi->cap.num_alt_modes;
@@ -805,6 +819,12 @@ static int ucsi_register_altmodes(struct ucsi_connector *con, u8 recipient)
 			if (!alt[j].svid)
 				return 0;
 
+			/* The list is read again on a Supported CAM change */
+			if (recipient == UCSI_RECIPIENT_SOP &&
+			    ucsi_altmode_registered(con->partner_altmode,
+						    alt[j].svid, alt[j].mid))
+				continue;
+
 			/*
 			 * Check for duplicates in current batch and already
 			 * registered altmodes. Skip if duplicate found.

-- 
2.47.3

