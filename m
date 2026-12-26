From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:34 +0200
Subject: [PATCH v2 02/35] usb: typec: altmodes/displayport: don't enter a
 mode that is already active
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-2-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1609;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=eNkTuKUvcE/o7ajpBHXSkoGBRjMYOKKkJ6Ea+hdvzNg=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SPGOYOSmjc+DD4VTmfubCUF+d7SCyC4f/Yd
 OI640hj5iyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EjwAKCRCLPIo+Aiko
 1dauB/9p04Vf10Y37ASMlQI3aNcipimFN5mh1gEzz69U7TLN02pQyYV1eAre4wAYqDs+uiLhJKl
 m+vxadeYfcQdYX8Zy3gLEZWKmwohRI+lXSS+DUL3BULU7259dNN0sjqTzqND3ciVHXAM7D1MX8k
 sjl5+itwDEKpg2Dppfzsl/XprnZutmc83/4xdBhFsXEubexyT+QF2veZMGheXIk/gmaJs48j56B
 CScDoV7QhgH27bhkfixg2+7rW9+z7CQuVMEjwIKmc6yNhvXzcL+xJFMHbplBuQYblts96yl/mOP
 ZNlcVWef7pML5ZCD8trp3+iUlamNVMM+QyCgI7qjHEymbSSb
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the PD controller enters alternate modes on its own, the port
driver marks the partner mode active as soon as it learns about it.
UCSI does it right after registering the partner modes, cros_ec_typec
on the mux event from the EC. If typec_displayport is a module, it is
loaded from the uevent of the new partner mode, so it gets bound to a
mode that is already active.

The driver then starts by entering the mode again.
typec_altmode_enter() returns early for an active mode, so no Enter Mode
ACK ever arrives, and the driver never sends the Status Update and the
Configure commands. The mux is not set up and HPD is never signalled.

Start with the Status Update if the mode is already active.

Fixes: 0e3bb7d6894d ("usb: typec: Add driver for DisplayPort alternate mode")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/altmodes/displayport.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/altmodes/displayport.c b/drivers/usb/typec/altmodes/displayport.c
index 7708a3dddd28..0e05df9424ec 100644
--- a/drivers/usb/typec/altmodes/displayport.c
+++ b/drivers/usb/typec/altmodes/displayport.c
@@ -844,7 +844,10 @@ int dp_altmode_probe(struct typec_altmode *alt)
 		return 0;
 
 	typec_altmode_set_ops(alt, &dp_altmode_ops);
-	if (!alt->mode_selection) {
+	if (alt->active) {
+		dp->state = DP_STATE_UPDATE;
+		schedule_work(&dp->work);
+	} else if (!alt->mode_selection) {
 		dp->state = plug ? DP_STATE_ENTER_PRIME : DP_STATE_ENTER;
 		schedule_work(&dp->work);
 	}

-- 
2.47.3

