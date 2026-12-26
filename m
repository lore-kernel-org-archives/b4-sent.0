From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:43 +0200
Subject: [PATCH v2 11/35] usb: typec: mux: ptn36502: handle the audio and
 debug accessory modes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-11-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1363;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=2tiMmyOpQoTC6LoSTEnLK7WWqnkD4n+U+ww3VkuJTrY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SV+wS2H+4FZZMO22iDVYguSJnXTADq7ltUQ
 BL3cjbE5CGJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/ElQAKCRCLPIo+Aiko
 1RrVB/47bbFdh6NR+QErMw5GW4VJaIOALwhFrylrFo5oILs2GPqyXTM3wrefrHTa5QMHvyTdtM0
 tWOKhVrNLFX/OmDKqj3omdtm3La1Y54YM19RFc7fEjHqcxNjo0hYUS/n8hn9Pa06BeEEZZoXS75
 PwilxZVW0j5PvaFHyeH7hu2Q5lerGF8BxDNyUnAFQcDX8nCZH4CIF9YdmquLqT6qV98EfbUBvt8
 i63fpkg/WGfdPsW0ROgJ9Gq0p7ELqMHAjEVp0BGIjb2ebsGAZ4TaUJ9vKayDPxO96SnPulCAyHj
 UYVEhzrvD5m31UM4rQF5B7TCf34rpaUjZZm5sbxROL892mKh
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The retimer rejects the audio and debug accessory modes with -EINVAL,
without passing them on to the next mux. The port drivers set them with
typec_set_mode(), so once it configures the retimers as well, setting them
fails before the port mux, such as an audio switch, gets configured.

Neither mode uses the SuperSpeed lanes. Put the retimer in the deep power
saving state, as for the safe state.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/mux/ptn36502.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/mux/ptn36502.c b/drivers/usb/typec/mux/ptn36502.c
index 0c39bfb863fa..7e83c098fec7 100644
--- a/drivers/usb/typec/mux/ptn36502.c
+++ b/drivers/usb/typec/mux/ptn36502.c
@@ -82,8 +82,14 @@ static int ptn36502_set(struct ptn36502 *ptn)
 	unsigned int ctrl1_val = 0;
 	unsigned int lane_ctrl_val = 0;
 	unsigned int link_ctrl_val = 0;
+	unsigned long mode = ptn->mode;
 
-	switch (ptn->mode) {
+	/* The accessory modes share their values with the DP states */
+	if (ptn->svid != USB_TYPEC_DP_SID &&
+	    (mode == TYPEC_MODE_AUDIO || mode == TYPEC_MODE_DEBUG))
+		mode = TYPEC_STATE_SAFE;
+
+	switch (mode) {
 	case TYPEC_STATE_SAFE:
 		/* Deep power saving state */
 		regmap_write(ptn->regmap, PTN36502_MODE_CTRL1_REG,

-- 
2.47.3

