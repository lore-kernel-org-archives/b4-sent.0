From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Wed, 16 Dec 2026 16:53:00 +0100
Subject: [PATCH v2 2/2] button: qcom-pmic: resolve linux,code labels during
 bind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-qcom-pie-button-fixes-v2-2-3bbe9669c42e@gmail.com>
References: <20261216-qcom-pie-button-fixes-v2-0-3bbe9669c42e@gmail.com>
In-Reply-To: <20261216-qcom-pie-button-fixes-v2-0-3bbe9669c42e@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot-qcom@groups.io, 
 u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797436379; l=1976;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=XzM7jT+6j4LZdtrIF6FFIHaALJuxfFmMq5ncsyF0Txw=;
 b=T5Nhc9VyjPQ8aG5UXQtsi4T+wz3mezLidMN28iaD9lFkh5RtqmlxBa8RUqz1bD4a+v1gi6Egs
 QUuO2tsb/oTBX/OpwNfK0vuFefzH3radG+TVX/RjcEZ+ch1vgewUZk+
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

button_qcom_pmic_bind() sets uc_plat->label from btn_data->label,
which defaults to "Volume Down" for resin nodes. qcom_pwrkey_probe()
updates the label from the node's linux,code property, but
button_get_by_label() matches uc_plat->label before probing the device.

On boards where resin is wired to KEY_VOLUMEUP, button_get_by_label()
cannot find "Volume Up" until the device has already been probed.
Move the linux,code label resolution into button_qcom_pmic_bind() so
Volume Up and Volume Down labels are accurate before probe, and keep
only the key code conversion in qcom_pwrkey_probe().

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/button/button-qcom-pmic.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/button/button-qcom-pmic.c b/drivers/button/button-qcom-pmic.c
index b823490d..2fa75c62 100644
--- a/drivers/button/button-qcom-pmic.c
+++ b/drivers/button/button-qcom-pmic.c
@@ -149,11 +149,9 @@ static int qcom_pwrkey_probe(struct udevice *dev)
 		switch (priv->code) {
 		case KEY_VOLUMEDOWN:
 			priv->code = KEY_DOWN;
-			uc_plat->label = "Volume Down";
 			break;
 		case KEY_VOLUMEUP:
 			priv->code = KEY_UP;
-			uc_plat->label = "Volume Up";
 			break;
 		}
 	}
@@ -184,6 +182,7 @@ static int button_qcom_pmic_bind(struct udevice *parent)
 		const struct qcom_pmic_btn_data *btn_data;
 		struct button_uc_plat *uc_plat;
 		const char *label;
+		u32 code;
 
 		if (!ofnode_is_enabled(node))
 			continue;
@@ -205,6 +204,16 @@ static int button_qcom_pmic_bind(struct udevice *parent)
 		}
 		uc_plat = dev_get_uclass_plat(dev);
 		uc_plat->label = btn_data->label;
+		if (!ofnode_read_u32(node, "linux,code", &code)) {
+			switch (code) {
+			case KEY_VOLUMEDOWN:
+				uc_plat->label = "Volume Down";
+				break;
+			case KEY_VOLUMEUP:
+				uc_plat->label = "Volume Up";
+				break;
+			}
+		}
 	}
 
 	return 0;

-- 
2.56.1

