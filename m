From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:41 +0200
Subject: [PATCH v2 09/35] usb: typec: mux: ps883x: handle the audio and
 debug accessory modes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-9-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1131;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=fzmsIeSzdDxpgawMHxeRWavelfHOthqSF7JAnqQt5oM=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SUHhPCHASngZeumaxrpZevXCN/OD6iLwST3
 UoyxK33BCyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/ElAAKCRCLPIo+Aiko
 1T/LCACZyVrwmL1iJ/Tm1IipCiScGXYmoDG4keHLsNEsGIasqhmdf+70q+5L7tFxmJcjvlYRQwp
 oyTcSiJrocE3PYjzyQd8LWuPBceZFkOvAoy3KmjpTQkrQ61QLOWydVmegXvw9jhhsajpbp+XJeN
 dOnRvFqDGSRgCpKnOoZ0xt+nuX9oRQ/Im3ueZKX/s7XS1x6g2rTZlICWLgGA26irlQ9uM4C0/OC
 EIeH8f8J4/OY9c0r0iUp2PucSIzlnZaXhn8kvIUefBv7fIAi7bVilVmYiPzk2Xjs5hLuMt+N7UM
 ynisYXc007g4766kCEnuUlkI9reGAgJUQaxIWtHPCfcK1ZWx
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The retimer rejects the audio and debug accessory modes with -EOPNOTSUPP.
The port drivers set them with typec_set_mode(), so once it configures the
retimers as well, setting them fails before the port mux, such as an audio
switch, gets configured.

The retimer has no configuration for either mode: the audio accessory
only uses the USB 2.0 pins, which don't go through it, and the debug
accessory signals are up to the accessory. Reset it, as for USB 2.0.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/mux/ps883x.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 66072a08d3bd..7dcfe617090b 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -283,6 +283,8 @@ static int ps883x_set(struct ps883x_retimer *retimer, struct typec_retimer_state
 			break;
 		/* USB2 pins don't even go through this chip */
 		case TYPEC_MODE_USB2:
+		case TYPEC_MODE_AUDIO:
+		case TYPEC_MODE_DEBUG:
 			reset = true;
 			break;
 		case TYPEC_STATE_USB:

-- 
2.47.3

