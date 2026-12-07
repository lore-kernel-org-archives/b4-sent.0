From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 07 Dec 2026 23:34:31 +0000
Subject: [PATCH v2 4/4] arm64: dts: qcom: Add Razer Edge Wi-Fi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-razer-edge-v2-4-f45990f9d4f9@fromdisposition.org>
References: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
In-Reply-To: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796686499; l=1681;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=Y0xXXbP5mO4ozdm+wUEtlxSBC572lwwipODSukv7O3k=;
 b=0f+FZqSlS+RhdUi7/d84VddWgQMidi71sKV8CDPkN/m+qduHK+8TsDrI0v74G8VIwQG/ShNOS
 6X6dZhUr25QCY9MzUt6jv4mM+TttDTqWTjrmQiLYL5O3VzrG9O4gCxF
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Wi-Fi model of the Razer Edge (RZ45-0461) is built on the PCB of the
5G model. It has no 5G module, no M.2 socket for it and no cellular
antennas; everything else is the same, so its devicetree is the common
part alone.

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
 arch/arm64/boot/dts/qcom/Makefile                     |  1 +
 arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts | 13 +++++++++++++
 2 files changed, 14 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/Makefile b/arch/arm64/boot/dts/qcom/Makefile
index 31cd4d94a..4b1d811e7 100644
--- a/arch/arm64/boot/dts/qcom/Makefile
+++ b/arch/arm64/boot/dts/qcom/Makefile
@@ -486,6 +486,7 @@ dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-hdk.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-microsoft-surface-duo2.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-mtp.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-razer-nicole-5g.dtb
+dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-razer-nicole-wifi.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-sony-xperia-sagami-pdx214.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-sony-xperia-sagami-pdx215.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8450-hdk.dtb
diff --git a/arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts b/arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts
new file mode 100644
index 000000000..aa578c373
--- /dev/null
+++ b/arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts
@@ -0,0 +1,13 @@
+// SPDX-License-Identifier: BSD-3-Clause
+/*
+ * Copyright (c) 2026, Demeter Barna <me@fromdisposition.org>
+ */
+
+/dts-v1/;
+
+#include "sm8350-razer-nicole.dtsi"
+
+/ {
+	model = "Razer Edge Wi-Fi";
+	compatible = "razer,nicole-wifi", "qcom,sm8350";
+};

-- 
2.53.0

