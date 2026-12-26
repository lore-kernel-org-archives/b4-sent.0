From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:04 +0200
Subject: [PATCH v2 32/35] usb: typec: ucsi: add a quirk for the alternate
 mode status below UCSI 2.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-32-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1977;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=gS7ZklPHPbR4C+LraoLxaVs3VNSZ6NvNXMrI4s9Ym40=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SjkiY6hXS/sAkbac/cvBZDroWwr9IW4R9Al
 v/MRCIFkxKJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EowAKCRCLPIo+Aiko
 1T4xCACGYXH9mMRQQLpVYbSctT19NzgCv0sg15wMC9wPd6vP+aKJgfusUMM+Tqmu12OKniUegde
 6gpZJofrZXt1myGePag8/HDfnYsiBhSICI48udVa6Vl6pLk10nELx/1dKM2PCA6FiWqeOMl9ZNy
 mf+rzH414oAsqbLTdKGi/IardmTwbSFS4N2kNTS1P/KE1XZfGTll6CIJjQtjdLseMiDEr8BrcOn
 aCiN37yRE60Of2aFrlmjFFgNe46fSepzxpyGuj/y4VQZiSX2BDiyjLg9mG0qe/Lpf5yOccdCP9h
 bH43fgerqwL0zfWR8bfVgz2BBqyWoVNnWV70KuAoy9bOTfuO
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GET_ATTENTION_VDO and GET_CAM_CS were added in UCSI 2.0, so the core
uses them only with a PPM reporting at least that version. A glue driver
can answer them for an older PPM: the PMIC GLINK one does, building the
alternate mode status from the firmware notifications.

Add a quirk to use the commands below UCSI 2.0.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c | 4 ++--
 drivers/usb/typec/ucsi/ucsi.h | 3 +++
 2 files changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index aef139205006..6f47d432be4e 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -1632,7 +1632,7 @@ bool ucsi_cam_cs_supported(struct ucsi *ucsi)
 	if (!(ucsi->cap.features & UCSI_CAP_ALT_MODE_DETAILS))
 		return false;
 
-	return ucsi->version >= UCSI_VERSION_2_0;
+	return ucsi->version >= UCSI_VERSION_2_0 || (ucsi->quirks & UCSI_ALTMODE_STATUS);
 }
 
 static bool ucsi_attention_supported(struct ucsi *ucsi)
@@ -1640,7 +1640,7 @@ static bool ucsi_attention_supported(struct ucsi *ucsi)
 	if (!(ucsi->cap.features & UCSI_CAP_GET_ATTENTION_VDO))
 		return false;
 
-	return ucsi->version >= UCSI_VERSION_2_0;
+	return ucsi->version >= UCSI_VERSION_2_0 || (ucsi->quirks & UCSI_ALTMODE_STATUS);
 }
 
 static void ucsi_handle_attention(struct ucsi_connector *con)
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index e10448e204c1..bd69f3ec4ca6 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -536,6 +536,9 @@ struct ucsi {
 
 /* The PPM reports the USB4 partner flags below UCSI 2.0 */
 #define UCSI_USB4_PARTNER_FLAGS	BIT(3)
+
+/* GET_ATTENTION_VDO and GET_CAM_CS are available below UCSI 2.0 */
+#define UCSI_ALTMODE_STATUS	BIT(4)
 };
 
 #define UCSI_MAX_DATA_LENGTH(u) (((u)->version < UCSI_VERSION_2_0) ? 0x10 : 0xff)

-- 
2.47.3

