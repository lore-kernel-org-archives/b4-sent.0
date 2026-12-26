From: Vladlen Grachev <webholt@gmail.com>
Date: Sat, 26 Dec 2026 20:32:07 +0000
Subject: [PATCH 2/3] arm64: dts: qcom: msm8996-oneplus-common: Set USB to
 peripheral mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-op3t-boot-usb-v1-2-e1592444dcf2@gmail.com>
References: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
In-Reply-To: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Vladlen Grachev <webholt@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798317136; l=862;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=OuqVw8iugm4Few5PZRuTwFEPm2tYYwxBZ6tiI8kgDGY=;
 b=rV7NPeMCuHcwOtI/z2q6k4wUSSanGLx56XAJ9iucgs9bKb+Qmf26IMExiHBWUmzGZGO8PbvGB
 8rLRoWxwjL6DN+KhcRifHxqx7p6cJTMnxLSRoZUpzNz0XdSIZ46jGia
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There is no upstream driver for the FUSB301 Type-C controller, so nothing
reports the USB role to the DWC3. Left in OTG mode it comes up as a host
and the phone never shows up as a USB device. Set it to peripheral mode,
as other Qualcomm phones without a role switch do.

Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
index 546ca9fcd9af..d6613cce5a50 100644
--- a/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi
@@ -791,6 +791,7 @@ &usb3 {
 };
 
 &usb3_dwc3 {
+	dr_mode = "peripheral";
 	phys = <&hsusb_phy1>;
 	phy-names = "usb2-phy";
 

-- 
2.56.1

