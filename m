From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: Add initial OnePlus Pad 3 support
Date: Sun, 06 Dec 2026 20:34:17 +0100
Message-Id: <20261206-arm64-dts-sm8750-oneplus-erhai-v1-0-52f223793285@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALm4FWsC/yXNQQ6CMBBA0auQWTtJW2gVr0JYlDLIGCmkA8SEc
 HerLt/m/wOEEpPAvTgg0c7Cc8zQlwLC6OODkPtsMMo4bZRDnyZXYb8KynS7WoVzpOW1CVIaPWO
 ofdnVQ2WtLiFHlkQDv3+Dpv1btu5JYf1W4Tw/l+XqsIIAAAA=
X-Change-ID: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585663; l=1409;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=jQRoTcLpjqfOvD52dwX/VkIdrYf2eSS6SAXVGnitBs4=;
 b=2PCmUu649wLbaKIgoyqERBjbyAYcox6jaiR9KBqR35YukSI+KmPqzW30IW6sSLNKy/jZNhuGw
 5G931YTZUhpCU3zEgugqLIy20+MKavE2kpxrIHY2/PpLoAzDb1Na9US
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the DT binding entry and initial board Devicetree for the OnePlus
Pad 3 (codename erhai), a tablet powered by the Qualcomm Snapdragon 8
Elite (SM8750) SoC.

This initial series covers the core platform components already
supported in mainline: PMICs and RPMh regulators, buttons, UFS storage,
USB-C (DWC3, M31 eUSB2 PHY, PMIH0108 repeater, QMP USB3/DP PHY,
WCD9395 USBSS, PMIC GLINK), Iris video codec, ADSP remoteproc, PMK8550
VADC channels, and UART7 console. Display panel, touchscreen, cameras,
wireless, and audio speakers will follow in separate series once their
driver bindings land upstream.

Validated with dt_binding_check and dtbs_check (W=1) and hardware-tested
on OnePlus Pad 3.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).

---
Lorenzo Golluscio (2):
      dt-bindings: arm: qcom: Add OnePlus Pad 3
      arm64: dts: qcom: Add OnePlus Pad 3

 Documentation/devicetree/bindings/arm/qcom.yaml   |   1 +
 arch/arm64/boot/dts/qcom/Makefile                 |   1 +
 arch/arm64/boot/dts/qcom/sm8750-oneplus-erhai.dts | 602 ++++++++++++++++++++++
 3 files changed, 604 insertions(+)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

