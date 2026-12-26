From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:42 +0200
Subject: [PATCH v2 10/35] usb: typec: mux: nb7vpq904m: handle the audio and
 debug accessory modes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-10-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1381;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=8L1rwUtbJk22xQB9VoRDkqBWQQLMHvcngIMEjIyoTZg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SV4RKqKTz7faPKmYQCAOHhGK4UP22g3GKJA
 IIu3GTEnBGJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/ElQAKCRCLPIo+Aiko
 1dm0B/9O+Aba3ao6v6gvFZs9JX5FCEzUTiL25MzjYC2j2l7rSSj40N1GYhGMWtPn7tTIXEzTz6X
 vDV4ci238siHLT9NPxYkbRdSVQt6PuKyNzbfOOdFc4REwcrHrjzbHneTbH8eLIW91M2ganBRAXs
 RJ4qQShY4AEUT3+Dlu4pRUvOQe5MNKm01vi2ZgKUm9TDKCMr66IUMblBOJqnMuNubS1EStBwTYv
 kEXc0G7G6zBdtRem2K81fm7ODCMb9LxD7BMTSDRbYCetn6SAuTV39gHP3tC0zabUtuVM+58QT6l
 rUnpJQ0kztqsAS4dJ9/3eQIQVNKeSDAeWKXO5BHRfV+S1QoA
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The retimer rejects the audio and debug accessory modes with -EINVAL,
without passing them on to the next mux. The port drivers set them with
typec_set_mode(), so once it configures the retimers as well, setting them
fails before the port mux, such as an audio switch, gets configured.

Neither mode uses the SuperSpeed lanes. Handle them as the safe state.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/mux/nb7vpq904m.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/mux/nb7vpq904m.c b/drivers/usb/typec/mux/nb7vpq904m.c
index d1856a3fd60c..f710e14028c6 100644
--- a/drivers/usb/typec/mux/nb7vpq904m.c
+++ b/drivers/usb/typec/mux/nb7vpq904m.c
@@ -107,8 +107,14 @@ static void nb7vpq904m_set_channel(struct nb7vpq904m *nb7, unsigned int channel,
 static int nb7vpq904m_set(struct nb7vpq904m *nb7)
 {
 	bool reverse = (nb7->orientation == TYPEC_ORIENTATION_REVERSE);
+	unsigned long mode = nb7->mode;
 
-	switch (nb7->mode) {
+	/* The accessory modes share their values with the DP states */
+	if (nb7->svid != USB_TYPEC_DP_SID &&
+	    (mode == TYPEC_MODE_AUDIO || mode == TYPEC_MODE_DEBUG))
+		mode = TYPEC_STATE_SAFE;
+
+	switch (mode) {
 	case TYPEC_STATE_SAFE:
 		regmap_write(nb7->regmap, GEN_DEV_SET_REG,
 			     GEN_DEV_SET_CHIP_EN |

-- 
2.47.3

