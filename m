From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:33 +0200
Subject: [PATCH v2 01/35] usb: typec: altmodes/displayport: set the mux
 before signalling HPD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-1-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1624;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=OWOpRedAE+zZds7F05xLlHR7mJ59j3799HSJlzrbnfs=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SOGta+JneN8WeVSCJIfvHaAMvdgobpiqNOG
 yirCswkPP2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EjgAKCRCLPIo+Aiko
 1TBRB/4lHNnRBjAfV/7T08f0gS0Jlt4GI7BJX7yNKuUCRWE4tgNzOzc4Jy+t4VDMv6ccFQxCSgi
 ytmk4g/Jj+E/eZl5xBktgpr4yHxUjqQQQ0S/3lvbQuRnAXb73HtcST5tsSoHPG8mm4UL15QTcAC
 7WtKaj+dDYGutNHvho8P57DznIVt1VvSDo7gxdYiQ8gPOJs3ePATOcxZMCnW/LI4lKCkNglNAXT
 c4iT3nG4IdKjAgBHu1IMkhifshmqplRqOPKcuE0j/qUESC60cG8oi6kDdw0lp8QAZpA41d2D5DC
 fRjUiQtrbAzlaN+DQOZtUCtO/qEgMtI+gLRKe8RUVrX6XpAE
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the HPD is already high in the status that leads to the first
configuration, the HPD event is sent once the configuration is
acknowledged, but before the mux is switched to the new pin assignment.
The DisplayPort controller starts the AUX transactions right away and
they fail until the mux catches up, so the sink is not detected.

Notify the mux first and signal HPD afterwards.

Fixes: 5a5ccd61cfd7 ("usb: typec: altmodes/displayport: Signal hpd when configuring pin assignment")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/altmodes/displayport.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/altmodes/displayport.c b/drivers/usb/typec/altmodes/displayport.c
index 0b4ed1d41f2b..7708a3dddd28 100644
--- a/drivers/usb/typec/altmodes/displayport.c
+++ b/drivers/usb/typec/altmodes/displayport.c
@@ -203,8 +203,13 @@ static int dp_altmode_status_update(struct dp_altmode *dp)
 
 static int dp_altmode_configured(struct dp_altmode *dp)
 {
+	int ret;
+
 	sysfs_notify(&dp->alt->dev.kobj, "displayport", "configuration");
 	sysfs_notify(&dp->alt->dev.kobj, "displayport", "pin_assignment");
+
+	ret = dp_altmode_notify(dp);
+
 	/*
 	 * If the DFP_D/UFP_D sends a change in HPD when first notifying the
 	 * DisplayPort driver that it is connected, then we wait until
@@ -222,7 +227,7 @@ static int dp_altmode_configured(struct dp_altmode *dp)
 		}
 	}
 
-	return dp_altmode_notify(dp);
+	return ret;
 }
 
 static int dp_altmode_configure_vdm(struct dp_altmode *dp, u32 conf)

-- 
2.47.3

