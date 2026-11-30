From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 30 Nov 2026 05:59:45 +0000
Subject: [PATCH 4/4] arm64: dts: qcom: Add Razer Edge Wi-Fi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-razer-edge-v1-4-7cc9274057ab@fromdisposition.org>
References: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
In-Reply-To: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796018424; l=1675;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=n4VX2VCbiQAa5a99r2Kb3wazQMoTt1IBl/7J+Df1jhU=;
 b=C/g41aTZu8P7dg2xLL6fCWvPZpJNkbjem7A8D/pgfFQo3fkFIRKhBDF3uNCWsyRQaIpm5S5cK
 x6to1eq6ZGfAPWbhTmUjjjzCIc+1s2JjS2JdjMEcPc/20EFyK4N8MSh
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
index 9a4868c4e..a93fda61c 100644
--- a/arch/arm64/boot/dts/qcom/Makefile
+++ b/arch/arm64/boot/dts/qcom/Makefile
@@ -466,6 +466,7 @@ dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-hdk.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-microsoft-surface-duo2.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-mtp.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-razer-nicole-5g.dtb
+dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-razer-nicole-wifi.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-sony-xperia-sagami-pdx214.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8350-sony-xperia-sagami-pdx215.dtb
 dtb-$(CONFIG_ARCH_QCOM)	+= sm8450-hdk.dtb
diff --git a/arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts b/arch/arm64/boot/dts/qcom/sm8350-razer-nicole-wifi.dts
new file mode 100644
index 000000000..5d8137a5b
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
+	model = "Razer Edge";
+	compatible = "razer,nicole-wifi", "qcom,sm8350";
+};

-- 
2.53.0

