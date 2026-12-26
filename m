From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:44:07 +0200
Subject: [PATCH v2 35/35] soc: qcom: pmic-glink: drop separate altmode
 driver support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-35-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3178;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=0EWEEIbK+6+vHrObCFqgsEhRgStsWp4ZpsKOKACC7NU=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SlA8mXWll5cknUMiyAm2knK3s9qeyNwQJB8
 07bmW3uJC+JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EpQAKCRCLPIo+Aiko
 1V+6B/0XkCZC6bJGwSYfzPlj3KoykSS6s2LoTCaw96g4vWEr8THsLKppUjKMiyEihU9HVSMUKrm
 +BnehiVJ/6ECpzK1StUCCNy8pU/tX9sGYKlnjbfOiIVOPKAORFE4L5d5c5vYtHzOOqcCKN/oAE+
 kmQR7r0b3krMgsAQGXgi5e8TofvxJydEZQ/jVPNcCNCsLFVFIkJ/uBAd1T0GTS2xnEkpZWPxD42
 9vwT2vwIUthuygUq16YzGzU5ae7QtYifWeys8unD16pQ+5f5z75moddagQ4UQ3FNgQQvsLVoL7C
 alS5gVJBreRAJ/WsHE5CkbThKm+6+5D4d6oQ6Hvt1C30oNLr
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>

As the separate pmic_glink_altmode driver has been merged to the
UCSI glink glue driver and the UCSI is now enabled on all platforms,
drop separate altmode device support in the pmic_glink driver.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@linaro.org>
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/soc/qcom/pmic_glink.c | 16 +---------------
 1 file changed, 1 insertion(+), 15 deletions(-)

diff --git a/drivers/soc/qcom/pmic_glink.c b/drivers/soc/qcom/pmic_glink.c
index 0e354fcd87c9..797931a2d0cd 100644
--- a/drivers/soc/qcom/pmic_glink.c
+++ b/drivers/soc/qcom/pmic_glink.c
@@ -19,7 +19,6 @@
 
 enum {
 	PMIC_GLINK_CLIENT_BATT = 0,
-	PMIC_GLINK_CLIENT_ALTMODE,
 	PMIC_GLINK_CLIENT_UCSI,
 };
 
@@ -37,7 +36,6 @@ struct pmic_glink {
 
 	const struct pmic_glink_data *data;
 
-	struct auxiliary_device altmode_aux;
 	struct auxiliary_device ps_aux;
 	struct auxiliary_device ucsi_aux;
 
@@ -331,15 +329,10 @@ static int pmic_glink_probe(struct platform_device *pdev)
 		if (ret)
 			goto out_release_pdr_handle;
 	}
-	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_ALTMODE)) {
-		ret = pmic_glink_add_aux_device(pg, &pg->altmode_aux, "altmode");
-		if (ret)
-			goto out_release_ucsi_aux;
-	}
 	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_BATT)) {
 		ret = pmic_glink_add_aux_device(pg, &pg->ps_aux, "power-supply");
 		if (ret)
-			goto out_release_altmode_aux;
+			goto out_release_ucsi_aux;
 	}
 
 	if (pg->data->charger_pdr_service_name && pg->data->charger_pdr_service_path) {
@@ -361,9 +354,6 @@ static int pmic_glink_probe(struct platform_device *pdev)
 out_release_aux_devices:
 	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_BATT))
 		pmic_glink_del_aux_device(pg, &pg->ps_aux);
-out_release_altmode_aux:
-	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_ALTMODE))
-		pmic_glink_del_aux_device(pg, &pg->altmode_aux);
 out_release_ucsi_aux:
 	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_UCSI))
 		pmic_glink_del_aux_device(pg, &pg->ucsi_aux);
@@ -381,8 +371,6 @@ static void pmic_glink_remove(struct platform_device *pdev)
 
 	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_BATT))
 		pmic_glink_del_aux_device(pg, &pg->ps_aux);
-	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_ALTMODE))
-		pmic_glink_del_aux_device(pg, &pg->altmode_aux);
 	if (pg->data->client_mask & BIT(PMIC_GLINK_CLIENT_UCSI))
 		pmic_glink_del_aux_device(pg, &pg->ucsi_aux);
 
@@ -392,7 +380,6 @@ static void pmic_glink_remove(struct platform_device *pdev)
 
 static const struct pmic_glink_data pmic_glink_adsp_data = {
 	.client_mask = BIT(PMIC_GLINK_CLIENT_BATT) |
-		       BIT(PMIC_GLINK_CLIENT_ALTMODE) |
 		       BIT(PMIC_GLINK_CLIENT_UCSI),
 	.charger_pdr_service_name = "tms/servreg",
 	.charger_pdr_service_path = "msm/adsp/charger_pd",
@@ -400,7 +387,6 @@ static const struct pmic_glink_data pmic_glink_adsp_data = {
 
 static const struct pmic_glink_data pmic_glink_soccp_data = {
 	.client_mask = BIT(PMIC_GLINK_CLIENT_BATT) |
-		       BIT(PMIC_GLINK_CLIENT_ALTMODE) |
 		       BIT(PMIC_GLINK_CLIENT_UCSI),
 };
 

-- 
2.47.3

