From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:44 +0200
Subject: [PATCH v2 12/35] platform/chrome: cros_typec_switch: skip the
 modes the EC isn't asked for
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-12-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1260;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=XQGOdvJ98xHgZovUR/Wfh8FDgSrXvSmI4+qd0dxnxyc=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SWOS78nlV3uzu0MRiuDNxTGSMOaqff+1M9o
 npg2ues9H2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/ElgAKCRCLPIo+Aiko
 1RwbCACOdluUEJNeOrmsMocpet9eRnbgWwm/bPl7TI8UfTgLjIcKQhSAaq3TFvL8YOlmhU1rIt1
 66A+8NmkUVDETmg7rDKW84LOdTdUI0+eqkuMIE7s2s92wl0LyBgfQQr9eHqdFTaROrFqZtY+ugN
 9Pmb7QC2DmLCSF9SsnRIbkAGqk+02HBuZyhbQokgabz5x2QODDhqMImULbDb7JCrJG7IN1+iNFd
 G65KZtZUq8wr6lXk5b/sjJkU9qqbHdhvYqTq7I3nbhK95Lnz7a9KdUK/gyYX82nnXp5bPI7Qqtl
 wabcxV02nVcwMYDGk4B71L3H2DFwqsNhoap3t57xH/kDXa6f
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The switch maps only the safe, USB and DisplayPort states to the EC mux
flags and rejects the rest with -EOPNOTSUPP. A port driver configuring
the retimer for an accessory mode, USB4 or Thunderbolt fails before the
mux gets configured.

The kernel has never requested these modes from the EC: cros_ec_typec
doesn't pass them to the retimer, and the muxes ignore -EOPNOTSUPP.
Accept them without sending a request, leaving the EC as it is.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/platform/chrome/cros_typec_switch.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/platform/chrome/cros_typec_switch.c b/drivers/platform/chrome/cros_typec_switch.c
index 81e2857ab452..69d7e1a89fa4 100644
--- a/drivers/platform/chrome/cros_typec_switch.c
+++ b/drivers/platform/chrome/cros_typec_switch.c
@@ -113,6 +113,10 @@ static int cros_typec_configure_mux(struct cros_typec_switch_data *sdata, int po
 	u8 mux_state;
 	int ret;
 
+	/* The EC has only been asked for the safe, USB and DisplayPort states */
+	if (mode >= TYPEC_STATE_MODAL && (!alt || alt->svid != USB_TYPEC_DP_SID))
+		return 0;
+
 	ret = cros_typec_get_mux_state(mode, alt);
 	if (ret < 0)
 		return ret;

-- 
2.47.3

