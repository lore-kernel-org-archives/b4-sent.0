From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 17 Dec 2026 14:02:43 +0100
Subject: [PATCH v2 8/8] configs: qcom_defconfig: enable SM8750 SoC drivers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-qcom-sm8750-support-v2-8-c3270d36bfa4@gmail.com>
References: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
In-Reply-To: <20261217-qcom-sm8750-support-v2-0-c3270d36bfa4@gmail.com>
To: Sumit Garg <sumit.garg@kernel.org>, u-boot@lists.u-boot-project.org, 
 u-boot-qcom@groups.io
Cc: Tom Rini <trini@konsulko.com>, Lukasz Majewski <lukma@nabladev.com>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Marek Vasut <marek.vasut+usb@mailbox.org>, 
 Sumit Garg <sumit.garg@oss.qualcomm.com>, Linus Walleij <linusw@kernel.org>, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797512562; l=1333;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=8tcgIsEBIC9+GsSrx1+ChhWsJfDunvVaHL6/2WWqpa4=;
 b=linnYzU4tcyLjSJwxb4TqyBhXjP5gq5sfGvXDfiR2KZAEFHXdC+RPRM29gr+XH7twLQx7nOis
 mKZ6fuo3Y7sARLxAED5XOHrkIQJbR7OKaiU0Ioi+z7LanRhB7KhmDw4
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the SM8750 clock, M31 eUSB2 PHY, and RPMh interconnect drivers in
the generic Qualcomm defconfig (PINCTRL_QCOM_SM8750 is enabled
automatically via PINCTRL_QCOM_GENERIC).

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Reviewed-by: Sumit Garg <sumit.garg@oss.qualcomm.com>
---
Changes in v2:
- No code changes. Add Sumit Garg's Reviewed-by.
---
 configs/qcom_defconfig | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/configs/qcom_defconfig b/configs/qcom_defconfig
index db399d92..eac76c49 100644
--- a/configs/qcom_defconfig
+++ b/configs/qcom_defconfig
@@ -70,6 +70,7 @@ CONFIG_CLK_QCOM_SM8150=y
 CONFIG_CLK_QCOM_SM8250=y
 CONFIG_CLK_QCOM_SM8550=y
 CONFIG_CLK_QCOM_SM8650=y
+CONFIG_CLK_QCOM_SM8750=y
 CONFIG_CLK_QCOM_SC7180=y
 CONFIG_CLK_QCOM_SC7280=y
 CONFIG_CLK_QCOM_X1E80100=y
@@ -93,6 +94,7 @@ CONFIG_INTERCONNECT=y
 CONFIG_INTERCONNECT_QCOM_RPMH=y
 CONFIG_INTERCONNECT_QCOM_SC7280=y
 CONFIG_INTERCONNECT_QCOM_SM8650=y
+CONFIG_INTERCONNECT_QCOM_SM8750=y
 CONFIG_IOMMU=y
 CONFIG_QCOM_HYP_SMMU=y
 CONFIG_MISC=y
@@ -116,6 +118,7 @@ CONFIG_PHY_QCOM_QMP_UFS=y
 CONFIG_PHY_QCOM_QUSB2=y
 CONFIG_PHY_QCOM_USB_SNPS_FEMTO_V2=y
 CONFIG_PHY_QCOM_SNPS_EUSB2=y
+CONFIG_PHY_QCOM_M31_EUSB2=y
 CONFIG_PINCTRL=y
 CONFIG_PINCONF=y
 CONFIG_PINCTRL_QCOM_GENERIC=y

-- 
2.56.1

