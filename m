From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:58 +0200
Subject: [PATCH v2 26/35] platform/chrome: cros_ec_typec: use
 typec_enter_usb() for USB4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-26-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1104;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=2wYGJS+AH3Aj3Z+jgFBxDnb+OcHCyQOOehPgGD9uOqY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8Sf2L/1+kk/ZZCTOXg22mX1xEuLqa2eHiLPE
 oimmsbBXqaJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EnwAKCRCLPIo+Aiko
 1VsLB/45cubEUzPnld3PoAD2opcoyAbGNH7G3bpividVP5pTGlfq7knzYvLw9op+iRkE59RRFIK
 yDL7yINPYhfFuB04m+Gz3il1WPxiN0/bdPE0PpFFDpelKPDkmHtc5sSfzD5yCiOqiQ6uZqyyl90
 TaZF3H4jbNyOrjyoYNQFpjaWtsLj+R/rzQI4W82P3VjxshrvyvEE1NAxHA/SI04gLg8L2+KMg/w
 lnqvy4pNnw+o8c722VSsqsnCDEvzWB91p4XDtcJbTDaaI0MA1ZPHYFKkRD/Y1Y0Y3LZX4vL5IZs
 gxhGBtx4zHcbapTJ1evIzeB3KIGdsI03TOB8vpa0YLA82MEZ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver configures the mux for USB4 directly, through its own mux
handle, but never passes the USB4 state to the retimers, unlike for the
other modes.

Use typec_enter_usb(), which configures both with the Enter_USB data.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/platform/chrome/cros_ec_typec.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/platform/chrome/cros_ec_typec.c b/drivers/platform/chrome/cros_ec_typec.c
index 4e2c6a1fdf71..b97c18a14e5d 100644
--- a/drivers/platform/chrome/cros_ec_typec.c
+++ b/drivers/platform/chrome/cros_ec_typec.c
@@ -772,10 +772,10 @@ static int cros_typec_enable_usb4(struct cros_typec_data *typec,
 				       USB_PD_CTRL_ACTIVE_LINK_UNIDIR);
 
 	port->state.alt = NULL;
-	port->state.data = &data;
+	port->state.data = NULL;
 	port->state.mode = TYPEC_MODE_USB4;
 
-	return typec_mux_set(port->mux, &port->state);
+	return typec_enter_usb(port->port, &data);
 }
 
 static int cros_typec_configure_mux(struct cros_typec_data *typec, int port_num,

-- 
2.47.3

