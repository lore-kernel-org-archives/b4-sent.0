From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:00 +0200
Subject: [PATCH v2 28/35] usb: typec: ucsi: use the USB4 partner flags
 reported by X1E
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-28-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3717;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=6URh0N9rcZmOoryNZ2TClGqflyz0Lq0rWFAlMc87/e0=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8ShkUD11lKrCLUDHy0Q36jJrh5o/Sfrc3Bt4
 1C5SP4cwe2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EoQAKCRCLPIo+Aiko
 1Z/iB/0YZJLPiyfg0tQAvnt/Jd/isKAaDATmtpu98vwHEi4tV/upjINrPdiMuCyntwPZnUfrbiN
 7cVR8bR8vfLgYCjNVNNDISofJr8jZhqq1g0U6Obwz2iwUEkDDmLRJSWYZqcwhx1jjwOhyMmWDH/
 9jAJJqFH5zBcH+cXmSx6FP2rMScDn871kIb3FekWLpIhaVh1e+CcXNqM0/tCxe8pFlsbn2X79lW
 EDDWivS9iiG+NAQCqasCgMCHZQHTn6WkHCTAlac7suX+fI0ZMhHpD1+kY84DhhTEr00fwzyMpJA
 O7VVqOSpswSCgZb2piQhBEd5qrdmAbycHLIRq0MZFHXGms+9
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The X1E PPM claims UCSI 1.2, but reports USB4 partners with the USB4
Gen3 partner flag. The core only looks at the USB4 flags from UCSI 2.0
on, so the partner never gets the USB4 mode.

Add a quirk to honour the USB4 partner flags below UCSI 2.0 and set it
for X1E.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/ucsi.c       | 23 ++++++++++++++---------
 drivers/usb/typec/ucsi/ucsi.h       |  3 +++
 drivers/usb/typec/ucsi/ucsi_glink.c |  3 ++-
 3 files changed, 19 insertions(+), 10 deletions(-)

diff --git a/drivers/usb/typec/ucsi/ucsi.c b/drivers/usb/typec/ucsi/ucsi.c
index a2e13d7a375b..d8971d571658 100644
--- a/drivers/usb/typec/ucsi/ucsi.c
+++ b/drivers/usb/typec/ucsi/ucsi.c
@@ -1328,6 +1328,18 @@ static void ucsi_pwr_opmode_change(struct ucsi_connector *con)
 	}
 }
 
+static bool ucsi_partner_usb4(struct ucsi_connector *con)
+{
+	bool flags = con->ucsi->quirks & UCSI_USB4_PARTNER_FLAGS;
+
+	if (UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN4) &&
+	    (flags || con->ucsi->version >= UCSI_VERSION_3_0))
+		return true;
+
+	return UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN3) &&
+	       (flags || con->ucsi->version >= UCSI_VERSION_2_0);
+}
+
 static int ucsi_register_partner(struct ucsi_connector *con)
 {
 	u8 pwr_opmode = UCSI_CONSTAT(con, PWR_OPMODE);
@@ -1372,11 +1384,7 @@ static int ucsi_register_partner(struct ucsi_connector *con)
 
 	con->partner = partner;
 
-	if (con->ucsi->version >= UCSI_VERSION_3_0 &&
-	    UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN4))
-		typec_partner_set_usb_mode(partner, USB_MODE_USB4);
-	else if (con->ucsi->version >= UCSI_VERSION_2_0 &&
-		 UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN3))
+	if (ucsi_partner_usb4(con))
 		typec_partner_set_usb_mode(partner, USB_MODE_USB4);
 
 	return 0;
@@ -1435,10 +1443,7 @@ static void ucsi_partner_change(struct ucsi_connector *con)
 				typec_set_mode(con->port, TYPEC_STATE_USB);
 		}
 
-		if (((con->ucsi->version >= UCSI_VERSION_3_0 &&
-		    UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN4)) ||
-		    (con->ucsi->version >= UCSI_VERSION_2_0 &&
-		    UCSI_CONSTAT(con, PARTNER_FLAG_USB4_GEN3))) && con->partner)
+		if (ucsi_partner_usb4(con) && con->partner)
 			typec_partner_set_usb_mode(con->partner, USB_MODE_USB4);
 	}
 
diff --git a/drivers/usb/typec/ucsi/ucsi.h b/drivers/usb/typec/ucsi/ucsi.h
index ca89d67d26b1..0236819e85b1 100644
--- a/drivers/usb/typec/ucsi/ucsi.h
+++ b/drivers/usb/typec/ucsi/ucsi.h
@@ -531,6 +531,9 @@ struct ucsi {
 
 /* USB4 connection can imply that USB communication is supported */
 #define UCSI_USB4_IMPLIES_USB	BIT(2)
+
+/* The PPM reports the USB4 partner flags below UCSI 2.0 */
+#define UCSI_USB4_PARTNER_FLAGS	BIT(3)
 };
 
 #define UCSI_MAX_DATA_LENGTH(u) (((u)->version < UCSI_VERSION_2_0) ? 0x10 : 0xff)
diff --git a/drivers/usb/typec/ucsi/ucsi_glink.c b/drivers/usb/typec/ucsi/ucsi_glink.c
index c48f467aa464..470745d175c5 100644
--- a/drivers/usb/typec/ucsi/ucsi_glink.c
+++ b/drivers/usb/typec/ucsi/ucsi_glink.c
@@ -380,7 +380,8 @@ static void pmic_glink_ucsi_destroy(void *data)
 static unsigned long quirk_sc8180x = UCSI_NO_PARTNER_PDOS;
 static unsigned long quirk_sc8280xp = UCSI_NO_PARTNER_PDOS | UCSI_DELAY_DEVICE_PDOS;
 static unsigned long quirk_sm8450 = UCSI_DELAY_DEVICE_PDOS;
-static unsigned long quirk_x1e80100 = UCSI_DELAY_DEVICE_PDOS | UCSI_USB4_IMPLIES_USB;
+static unsigned long quirk_x1e80100 = UCSI_DELAY_DEVICE_PDOS | UCSI_USB4_IMPLIES_USB |
+				      UCSI_USB4_PARTNER_FLAGS;
 
 static const struct of_device_id pmic_glink_ucsi_of_quirks[] = {
 	{ .compatible = "qcom,glymur-pmic-glink", .data = &quirk_sm8450, },

-- 
2.47.3

