From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 26 Dec 2026 15:43:54 +0200
Subject: [PATCH v2 22/35] usb: typec: ucsi: thunderbolt: support PPMs
 without alternate mode override
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-ucsi-glink-altmode-v2-22-1f61ceb72f8f@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2593;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=QJ7svhV8EJ3TXxgsy/xaGLkh3Iiu7NiFgxG3TlRN+II=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrL8SddvR8lMWzq5bbFq3iOYRbUMVp+YAfubTJ2
 KQ5YKHBAgqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay/EnQAKCRCLPIo+Aiko
 1aa6B/0RQ+dIQ60ahQ8NYfa/jTJExGFpHjSiSQxK7pPgvUHlIBmvUBxVhoIY/qu2m7VmDdXQe3S
 umV99EkSp95hj6jWVt/easxnVwnqyYEITmhWGVi+NsHy5EO0vemuBSFolHKk8GyHDaxhmShYfLn
 jdYNdE3b2u5atrTJkSyIYwBEJzlfLsDXGdzo0CQXIcFuXoXLvsE7RoYFetaruKKpEk6YhHqMK/D
 g4/7EmFHz0MUsnQ31/bPSOeRF3EcfytzqpQDfbKh7YZPf2uD4omaZ1nrwkWrbS7rzE23HkviE/Y
 pQLNj1EosZS2H99YuHT8v3riN//XbRbGiM+VGZgv4CvRgHr4
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Without UCSI_CAP_ALT_MODE_OVERRIDE the port Thunderbolt alternate mode
is registered without any operations. Entering the mode then fails with
-EOPNOTSUPP, so the Thunderbolt alternate mode driver never sets up the
mux and the retimer, even after the PPM has entered the mode on its
own, as the PPMs on PMIC GLINK platforms do.

Install the operations regardless, as is done for DisplayPort. Without
override only the mode already entered by the PPM can be acknowledged,
entering or exiting the mode from the OS side stays unsupported.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/usb/typec/ucsi/thunderbolt.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/typec/ucsi/thunderbolt.c b/drivers/usb/typec/ucsi/thunderbolt.c
index 212ed421dc13..470e210c86b2 100644
--- a/drivers/usb/typec/ucsi/thunderbolt.c
+++ b/drivers/usb/typec/ucsi/thunderbolt.c
@@ -22,6 +22,7 @@
  * @con: Pointer to UCSI connector structure
  * @alt: Pointer to typec altmode structure
  * @work: Work structure
+ * @override: The PPM supports alternate mode override
  * @cam: An offset into the list of alternate modes supported by the PPM
  * @header: VDO header
  * @sop: Cable plug the VDO is for, negative for the partner
@@ -30,6 +31,7 @@ struct ucsi_tbt {
 	struct ucsi_connector *con;
 	struct typec_altmode *alt;
 	struct work_struct work;
+	bool override;
 	int cam;
 	u32 header;
 	int sop;
@@ -122,6 +124,11 @@ static int ucsi_thunderbolt_enter(struct typec_altmode *alt, u32 *vdo)
 		goto err_unlock;
 	}
 
+	if (!tbt->override) {
+		ret = -EOPNOTSUPP;
+		goto err_unlock;
+	}
+
 	ret = ucsi_thunderbolt_set_altmode(tbt, true, *vdo);
 	ucsi_altmode_update_active(tbt->con);
 
@@ -136,6 +143,9 @@ static int ucsi_thunderbolt_exit(struct typec_altmode *alt)
 	struct ucsi_tbt *tbt = typec_altmode_get_drvdata(alt);
 	int ret;
 
+	if (!tbt->override)
+		return -EOPNOTSUPP;
+
 	if (!ucsi_con_mutex_lock(tbt->con))
 		return -ENOTCONN;
 
@@ -236,7 +246,7 @@ struct typec_altmode *ucsi_register_thunderbolt(struct ucsi_connector *con,
 	struct ucsi_tbt *tbt;
 
 	alt = typec_port_register_altmode(con->port, desc);
-	if (IS_ERR(alt) || !override)
+	if (IS_ERR(alt))
 		return alt;
 
 	tbt = devm_kzalloc_obj(&alt->dev, *tbt);
@@ -245,6 +255,7 @@ struct typec_altmode *ucsi_register_thunderbolt(struct ucsi_connector *con,
 		return ERR_PTR(-ENOMEM);
 	}
 
+	tbt->override = override;
 	tbt->cam = offset;
 	tbt->con = con;
 	tbt->alt = alt;

-- 
2.47.3

