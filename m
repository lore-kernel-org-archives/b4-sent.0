From: Vladlen Grachev <webholt@gmail.com>
Date: Wed, 30 Dec 2026 19:50:20 +0000
Subject: [PATCH 4/4] arm64: dts: qcom: msm8996-oneplus3t: Add the S6E3FA3
 panel variant
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-op3t-panel-v1-4-86800fa5ea80@gmail.com>
References: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
In-Reply-To: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
To: Vladlen Grachev <webholt@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798660279; l=3086;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=i4SFZXnXA1COO81XF7gT/6bFIc1JDMlJS6ShUa6ktNQ=;
 b=ouT/aBNo94xQBj7WLSl9OtqpgTcE18ruazbceCC3oCbXCfKA43vYE964luIfpECKG2ychTfSU
 TPjby1lppN9B2ESjgNUzoMTN9ZWatxjpg4DXUDt+vwqeaXmC4I4aQeT
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some OnePlus 3T units have the Samsung S6E3FA3 panel instead of the
S6E3FA5, so they need a different panel compatible. Split the 3T dts
into a dtsi and a dts for each panel.

Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 arch/arm64/boot/dts/qcom/Makefile                          |  3 ++-
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa3.dts     | 14 ++++++++++++++
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa5.dts     | 14 ++++++++++++++
 .../qcom/{msm8996-oneplus3t.dts => msm8996-oneplus3t.dtsi} |  4 ----
 4 files changed, 30 insertions(+), 5 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/Makefile b/arch/arm64/boot/dts/qcom/Makefile
index 61659615615e..b725041ac1d3 100644
--- a/arch/arm64/boot/dts/qcom/Makefile
+++ b/arch/arm64/boot/dts/qcom/Makefile
@@ -189,7 +189,8 @@ dtb-$(CONFIG_ARCH_QCOM)	+= msm8994-sony-xperia-kitakami-sumire.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8994-sony-xperia-kitakami-suzuran.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-mtp.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-oneplus3.dtb
-dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-oneplus3t.dtb
+dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-oneplus3t-s6e3fa3.dtb
+dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-oneplus3t-s6e3fa5.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-sony-xperia-tone-dora.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-sony-xperia-tone-kagura.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= msm8996-sony-xperia-tone-keyaki.dtb
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa3.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa3.dts
new file mode 100644
index 000000000000..d1e7f0dc62a1
--- /dev/null
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa3.dts
@@ -0,0 +1,14 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * OnePlus 3T with the Samsung S6E3FA3 panel.
+ */
+
+#include "msm8996-oneplus3t.dtsi"
+
+/ {
+	model = "OnePlus 3T (S6E3FA3)";
+};
+
+&panel {
+	compatible = "samsung,s6e3fa3";
+};
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa5.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa5.dts
new file mode 100644
index 000000000000..b284efa0cc1e
--- /dev/null
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t-s6e3fa5.dts
@@ -0,0 +1,14 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * OnePlus 3T with the Samsung S6E3FA5 panel.
+ */
+
+#include "msm8996-oneplus3t.dtsi"
+
+/ {
+	model = "OnePlus 3T (S6E3FA5)";
+};
+
+&panel {
+	compatible = "samsung,s6e3fa5";
+};
diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dtsi
similarity index 95%
rename from arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
rename to arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dtsi
index ab47d95467db..1d7b27c5aff6 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dtsi
@@ -40,10 +40,6 @@ &mss_pil {
 	status = "okay";
 };
 
-&panel {
-	compatible = "samsung,s6e3fa5";
-};
-
 &slpi_pil {
 	firmware-name = "qcom/msm8996/oneplus3t/slpi.mbn";
 	px-supply = <&vreg_lvs2a>;

-- 
2.56.1

