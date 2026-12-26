From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:05 +0200
Subject: [PATCH v2 33/35] usb: typec: ucsi: glink: simplify notification
 handling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-33-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3490;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=lpWtBnSqhCKlFE3nwWI9Jru0ggtPa8rIl8uEODC72JY=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SkSHWOlv0/nhRbNddDVOBxq/N7HDT8LOzid
 Koy8Vv1siyJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EpAAKCRCLPIo+Aiko
 1Rm7B/9Rl2X0uBOygNSr12Sjd/MZT7MIabYWeQ6Ta+jP6eHFszGTZfamG0UGfrIdRsnNsQ4PSyC
 jzf7k+XADfRHHZdLjmOu56oYY2ZNfMutM2amrjxP2G/ZdMGYv81KjPzWGf5Ie6Ax0ncfaiy5O0R
 2AKJogpngRF1UR0JEND+qUL+jnBBXqAUsN6BEKBfcIfBREFS8vXIIRqLurugArmcs6pL6Ag/OlQ
 9UrhcCtq0dYSeX4iaxxAkh84TH793ahGYamKZe1iXQuNHtuNaIHd1DPafeHWa11rm6hHdT1etq8
 8/jDOWnI7MXY1GFl8RZhR09notaIsURtChlKVUpKuHnmb9CQ
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>

All platforms except Qualcomm SC8180X pass CCI in the notification
message. Use it instead of going back and forth over RPMSG
interface to read CCI.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi_glink.c | 44 +++++++++++++++++++++++++++++++++++--
 1 file changed, 42 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi_glink.c b/drivers/usb/typec/ucsi/ucsi_glink.c
index 470745d175c5..03a525f3792f 100644
--- a/drivers/usb/typec/ucsi/ucsi_glink.c
+++ b/drivers/usb/typec/ucsi/ucsi_glink.c
@@ -6,6 +6,7 @@
 #include <linux/auxiliary_bus.h>
 #include <linux/module.h>
 #include <linux/mutex.h>
+#include <linux/of.h>
 #include <linux/of_device.h>
 #include <linux/property.h>
 #include <linux/soc/qcom/pdr.h>
@@ -300,6 +301,21 @@ static void pmic_glink_ucsi_write_ack(struct pmic_glink_ucsi *ucsi, const void *
 	complete(&ucsi->write_ack);
 }
 
+/* used everywhere except sc8180x */
+static void pmic_glink_ucsi_notify_ind(struct pmic_glink_ucsi *ucsi, const void *data, size_t len)
+{
+	const struct ucsi_notify_ind_msg *msg;
+
+	if (len != sizeof(*msg)) {
+		dev_err_ratelimited(ucsi->dev, "Unexpected notification struct size %zd\n", len);
+		return;
+	}
+
+	msg = data;
+
+	ucsi_notify_common(ucsi->ucsi, le32_to_cpu(msg->notification));
+}
+
 static void pmic_glink_ucsi_notify(struct work_struct *work)
 {
 	struct pmic_glink_ucsi *ucsi = container_of(work, struct pmic_glink_ucsi, notify_work);
@@ -334,7 +350,7 @@ static void pmic_glink_ucsi_register(struct work_struct *work)
 	}
 }
 
-static void pmic_glink_ucsi_callback(const void *data, size_t len, void *priv)
+static void pmic_glink_ucsi_callback_sc8180x(const void *data, size_t len, void *priv)
 {
 	struct pmic_glink_ucsi *ucsi = priv;
 	const struct pmic_glink_hdr *hdr = data;
@@ -352,6 +368,24 @@ static void pmic_glink_ucsi_callback(const void *data, size_t len, void *priv)
 	}
 }
 
+static void pmic_glink_ucsi_callback(const void *data, size_t len, void *priv)
+{
+	struct pmic_glink_ucsi *ucsi = priv;
+	const struct pmic_glink_hdr *hdr = data;
+
+	switch (le32_to_cpu(hdr->opcode)) {
+	case UC_UCSI_READ_BUF_REQ:
+		pmic_glink_ucsi_read_ack(ucsi, data, len);
+		break;
+	case UC_UCSI_WRITE_BUF_REQ:
+		pmic_glink_ucsi_write_ack(ucsi, data, len);
+		break;
+	case UC_UCSI_USBC_NOTIFY_IND:
+		pmic_glink_ucsi_notify_ind(ucsi, data, len);
+		break;
+	}
+}
+
 static void pmic_glink_ucsi_pdr_notify(void *priv, int state)
 {
 	struct pmic_glink_ucsi *ucsi = priv;
@@ -402,6 +436,7 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 	struct pmic_glink_ucsi *ucsi;
 	struct device *dev = &adev->dev;
 	const struct of_device_id *match;
+	bool sc8180x_glink;
 	int ret;
 
 	ucsi = devm_kzalloc_obj(dev, *ucsi);
@@ -461,8 +496,13 @@ static int pmic_glink_ucsi_probe(struct auxiliary_device *adev,
 		ucsi->port_orientation[port] = desc;
 	}
 
+	sc8180x_glink = of_device_is_compatible(dev->parent->of_node,
+						"qcom,sc8180x-pmic-glink");
+
 	ucsi->client = devm_pmic_glink_client_alloc(dev, PMIC_GLINK_OWNER_USBC,
-						    pmic_glink_ucsi_callback,
+						    sc8180x_glink ?
+							    pmic_glink_ucsi_callback_sc8180x :
+							    pmic_glink_ucsi_callback,
 						    pmic_glink_ucsi_pdr_notify,
 						    ucsi);
 	if (IS_ERR(ucsi->client))

-- 
2.47.3

