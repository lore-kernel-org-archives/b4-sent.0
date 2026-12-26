From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:38 +0200
Subject: [PATCH v2 06/35] usb: typec: ucsi: gaokun: leave the USB and safe
 states to the UCSI core
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-6-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1478;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=EYiAhOeQjMhAgDx6EaEcVWc0XDGldBjWykSBQsPyqew=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SSvE6EgBcsJmHZGdMXNkk1WcDY2jwthJJny
 nS/2ZIgzSeJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EkgAKCRCLPIo+Aiko
 1UdPB/9RWsTWi+uYtgl3e/zWu0cW8W+cG5TMPejFs78pMUlpoxWApZM8up5oe6bp29ASJolBNXm
 dq2qEjq4PJuz6n/Tahd7rvHoAFfJf+FXvef1m3yifTRZM/ciHmRpfO7vKkfFub8g3BoaL7EOrFE
 pf5D2kd5zKMq+Mc3FZor8G1eXA0ie9e4ctaKxAmI1Ep0slNknTLL0/TjVk5S6og74HHOOm/par4
 OXleCg2vLxp5PtjvJSj9ssKgzdHCd8WZTCifAB0wQPROUFAuRWsjN+HXW35quK36wdO0X7Kv0m2
 LDN/GYCoe+DW6zozGvQJZvfisCp7XN1God4LT4MxmMhnkKwB
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The glue programs the mux on every EC USB event, including the plain USB
and the disconnected states. The UCSI core sets the same mux from the
connector status, including the accessory modes, which the EC doesn't
report. Whichever runs last wins, so an EC event handled after the
partner change can switch an audio accessory back to USB.

Only program the mux for DisplayPort and leave the other states to the
UCSI core.

Fixes: 1c2b66a7d725 ("usb: ucsi: huawei_gaokun: support mode switching")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c b/drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c
index 6a9d50c1c11f..dfa57e78266a 100644
--- a/drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c
+++ b/drivers/usb/typec/ucsi/ucsi_huawei_gaokun.c
@@ -322,9 +322,11 @@ static void gaokun_ucsi_handle_usb_mode(struct gaokun_ucsi_port *port)
 		return;
 	}
 
-	ret = typec_mux_set(port->typec_mux, &port->state);
-	if (ret)
-		dev_err(uec->dev, "failed to set mux %d\n", ret);
+	if (port->svid == USB_TYPEC_DP_SID) {
+		ret = typec_mux_set(port->typec_mux, &port->state);
+		if (ret)
+			dev_err(uec->dev, "failed to set mux %d\n", ret);
+	}
 
 	/* UCSI callback .connector_status() have set orientation */
 	if (port->bridge && port->svid == USB_TYPEC_DP_SID)

-- 
2.47.3

