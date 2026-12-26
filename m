From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:51 +0200
Subject: [PATCH v2 19/35] usb: typec: ucsi: return to USB once the PPM
 exits the alternate mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-19-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1658;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=+cgj6SzSyCUPvm2IGpJoWxxdMshf+8Wfcptf05wN2Uc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SbQgUroOjm3iGsAkR5bZq1kZqEaqmhPpPqs
 0ShLweMbteJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EmwAKCRCLPIo+Aiko
 1azICACdjEpyhBISusKK21wIZS+22wmZXhMCjuqrwTwKQwlNYyQp/OnIeaPfr2aRAx5n2AvyX08
 feeUlWxzc6XHVW1aEdrdr0KONbHBYNXwluaifc1/RsdqG/r6Oq75JwK+K/Cy/HKyZEGbrXBSu6N
 w3125B9nINDbwsOfNZ/flwo7IvaLRfWQIjhFuiKLyxChjY8+AG8PkB6d4XtihaE4yiv7Wb9EwHs
 B/056LEWaiY32HerYI7KLnEt5oZ8H+gLPIgOXttQfeZJOZ5scvcWaYsNScVMLQNomWmcfJ8yfI/
 T0fDNqHZqQabc2jX8czV9Q+4R0qIO7Mgox8aXj8MeRDVMZPO
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Once the partner is in an alternate mode the core leaves the mux to the
alternate mode driver. If the PPM exits the mode while the partner stays
connected, nothing switches the mux back: the alternate mode drivers
don't touch it when the exit is acknowledged, and the connector status
is not changed, so the port stays configured for the mode the partner
has left and USB doesn't work.

Switch the port back to USB when the PPM leaves the last active mode of
a partner supporting USB.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index 2ec6aa207830..801611296a65 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -371,6 +371,7 @@ static void ucsi_altmode_ppm_update(struct typec_altmode *alt)
 void ucsi_altmode_update_active(struct ucsi_connector *con)
 {
 	const struct typec_altmode *altmode = NULL;
+	bool exited = false;
 	u64 command;
 	u16 svid = 0;
 	int ret;
@@ -396,10 +397,15 @@ void ucsi_altmode_update_active(struct ucsi_connector *con)
 		bool active = alt->active;
 
 		typec_altmode_update_active(alt, alt == altmode);
-		if (alt->active != active)
+		if (alt->active != active) {
 			ucsi_altmode_ppm_update(alt);
+			exited |= active;
+		}
 	}
 
+	if (exited && !altmode && UCSI_CONSTAT(con, PARTNER_FLAG_USB))
+		typec_set_mode(con->port, TYPEC_STATE_USB);
+
 	if (altmode)
 		svid = altmode->svid;
 	typec_altmode_state_update(con->partner, svid, 0);

-- 
2.47.3

