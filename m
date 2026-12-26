From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:39 +0200
Subject: [PATCH v2 07/35] usb: typec: ucsi: glink: check message data sizes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-7-1f61ceb72f8f@oss.qualcomm.com>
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
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Dmitry Baryshkov <lumag@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2405;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=Ye5RcRr3RkOvG/E259JTN1zuNkNflGcs1FEYgqhtXK8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8ST19fDRMAJkuduzcctT+lRWCMeExh8+r5bd
 DVfyif5xBuJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EkwAKCRCLPIo+Aiko
 1dwlCACBEfmUDWsFvoIZVuH6WQWH4WnF3a22OQlcBk3jtS6ArALhcb5kRsZHAk3SUx64wcoDvnw
 SJByXRWNq2/6Ors97MgzyxlWo1s3ZYM3kNpqWRDBujmXeRSppMXD4s9mSI8CJyCLqnux3Xhx9Z9
 p3W9nVdjM51R+0GtKYxEXICJMUoUkYS4DjzwHvLB3WF/pxT8LYDsWO3CCM8+seOSLgx5hAcLjuo
 hTgJ5qAIFzUF/zp0IUQoZyLT/nnkTyiNxLLxUHcnDUtj8siVQmgDw2YpUY8Lu6JI/k13F+CPLDV
 Ohvbz3Zfr7uWtUrQHiOK0MXS3YvIrRYx4mrngC+yb37cdtv3
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>

The driver gets data from the DSP firmware. Sanitize data size before
reading corresponding message structures. With the exact size check
the read buffer length no longer needs clamping, drop it.

Fixes: 62b5412b1f4a ("usb: typec: ucsi: add PMIC Glink UCSI driver")
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi_glink.c | 21 +++++++++++++--------
 1 file changed, 13 insertions(+), 8 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi_glink.c b/drivers/usb/typec/ucsi/ucsi_glink.c
index 2696e0b978f6..a9afb0224d44 100644
--- a/drivers/usb/typec/ucsi/ucsi_glink.c
+++ b/drivers/usb/typec/ucsi/ucsi_glink.c
@@ -238,7 +238,7 @@ static const struct ucsi_operations pmic_glink_ucsi_ops = {
 	.connector_status = pmic_glink_ucsi_connector_status,
 };
 
-static void pmic_glink_ucsi_read_ack(struct pmic_glink_ucsi *ucsi, const void *data, int len)
+static void pmic_glink_ucsi_read_ack(struct pmic_glink_ucsi *ucsi, const void *data, size_t len)
 {
 	u32 ret_code, resp_len, buf_len = 0;
 	u8 *buf;
@@ -270,12 +270,10 @@ static void pmic_glink_ucsi_read_ack(struct pmic_glink_ucsi *ucsi, const void *d
 
 	resp_len = sizeof(struct pmic_glink_hdr) + buf_len + sizeof(u32);
 
-	if (len > resp_len)
+	if (len != resp_len) {
+		dev_err_ratelimited(ucsi->dev, "Unexpected read ack struct size %zd\n", len);
 		return;
-
-	/* Ensure that buffer_len leaves space for ret_code to be read back from memory */
-	if (buf_len > len - sizeof(struct pmic_glink_hdr) - sizeof(u32))
-		buf_len = len - sizeof(struct pmic_glink_hdr) - sizeof(u32);
+	}
 
 	memcpy(&ret_code, buf + buf_len, sizeof(u32));
 	if (ret_code)
@@ -285,9 +283,16 @@ static void pmic_glink_ucsi_read_ack(struct pmic_glink_ucsi *ucsi, const void *d
 	complete(&ucsi->read_ack);
 }
 
-static void pmic_glink_ucsi_write_ack(struct pmic_glink_ucsi *ucsi, const void *data, int len)
+static void pmic_glink_ucsi_write_ack(struct pmic_glink_ucsi *ucsi, const void *data, size_t len)
 {
-	const struct ucsi_write_buf_resp_msg *resp = data;
+	const struct ucsi_write_buf_resp_msg *resp;
+
+	if (len != sizeof(*resp)) {
+		dev_err_ratelimited(ucsi->dev, "Unexpected write ack struct size %zd\n", len);
+		return;
+	}
+
+	resp = data;
 
 	if (resp->ret_code)
 		return;

-- 
2.47.3

