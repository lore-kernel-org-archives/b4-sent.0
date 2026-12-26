From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:57 +0200
Subject: [PATCH v2 25/35] usb: typec: tipd: use typec_enter_usb() for USB4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-25-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1050;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=eKcxhD6xXY9dDsfHyvK9G7nOQpAp9U21uHxwELPM+A8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8Sfv6aSo3Gwc+sM7W4DlP2s57t6O1Vk1isyF
 4ByXM17OlWJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EnwAKCRCLPIo+Aiko
 1cKOCACi6jirxNikughXStQQuWhpHmPGng0Zhu+RFZL83U1BenWpGdMZYNIias4ckzkc5YSsadb
 6KBJZZjGOxQ2nfC3OjCA9oXILMw5ucWjEbFeDGfTHbfypk7Btltnh+9v4L1E3x4nPVbtOKCYXgw
 ib9YwcjbCzwX0o4SBvLzU++Ccd/m46ijoxsbloJjUIxTpW4EPRxGzJA8It2WQgChWgK4fa1vXoZ
 UT8YjLQ8fpLD1ke7tHqCRK3g2Z7THzT4aeoWz+7RnyF0nWTEbLROhRxumHij2Hpd4wkapEvLlzX
 XVsz8aLvNOJ79hIMRESjjSwBAcJq1oPzXYVVyaKfMJaEU72U
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver configures the mux for USB4 directly, through its own mux
handle, and leaves the retimers of the port unconfigured.

Use typec_enter_usb(), which configures both with the Enter_USB data.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/tipd/core.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/usb/typec/tipd/core.c b/drivers/usb/typec/tipd/core.c
index c9a8f28fc4b8..f4becf7af743 100644
--- a/drivers/usb/typec/tipd/core.c
+++ b/drivers/usb/typec/tipd/core.c
@@ -758,9 +758,8 @@ static void cd321x_typec_update_mode(struct tps6598x *tps, struct cd321x_status
 			!!(st->data_status & TPS_DATA_STATUS_ACTIVE_LINK_TRAIN);
 
 		cd321x->state.alt = NULL;
-		cd321x->state.data = &eusb_data;
 		cd321x->state.mode = TYPEC_MODE_USB4;
-		typec_mux_set(cd321x->mux, &cd321x->state);
+		typec_enter_usb(cd321x->tps.port, &eusb_data);
 	} else {
 		if (cd321x->state.alt == NULL && cd321x->state.mode == TYPEC_STATE_USB)
 			return;

-- 
2.47.3

