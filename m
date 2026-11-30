From: Demeter Barna <me@fromdisposition.org>
Subject: [PATCH 0/4] arm64: dts: qcom: Add Razer Edge
Date: Mon, 30 Nov 2026 05:59:41 +0000
Message-Id: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWti6hLxKmLR1mAskCkixLsrl
 l9Ozn+BJ2HyUEUXCO3seZ4CMI7ADWbqSXEbDDrRBWKaKDEniaI2LNpinpWY2cJYCIdFqOPji9X
 Nb7/Zkdz6FuC+H8xTi9xuAAAA
X-Change-ID: 20261130-razer-edge-2b154814b6ab
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796018424; l=2243;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=PStyseM7+zJ7w93VOqqeRB9gZuBmCdptaBGO4kDwKN4=;
 b=50tmWbU/T7ojW1CCpyhMaNZseyN5LhRlEUiVtoS6y2baQC/vcjevBjwtN2hHadriSboxgUnZE
 /Ej0lylg3sqATrKyDXALwARNVba54VTTQUMpSz3ZqxPKcBbZhX8IBFT
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Razer Edge is a handheld game console on the Snapdragon G3x Gen 1
(SM8350) with a 1080x2400 Visionox VTDR6130 AMOLED panel and a WCN6855
for Wi-Fi and Bluetooth. It comes as a Wi-Fi model and a 5G model; the
5G model adds a Quectel RM510Q-GL on PCIe1.

This series adds the vendor prefix, the board compatibles and the
devicetrees for both models.

Tested on the 5G model with next-20261127 plus [1] and [2]: display,
GPU, UFS, Wi-Fi, Bluetooth, USB-C in device mode with role switching,
battery, the ADSP, CDSP and SLPI, thermal, the keys and the microSD
slot. Sound, the fan, the touchscreen and the haptics will follow in
separate series.

The device boots through U-Boot, so there is no qcom,msm-id or
qcom,board-id.

The series has no build or apply dependencies. Two patches still under
review are needed at run time for the full feature set:
- display: "iommu/arm-smmu-qcom: Add SM8350 MDSS compatible" [1]
- Wi-Fi: "wifi: ath11k: enable support for WCN6851" (2/7) [2]

Razer's downstream kernel has one devicetree for both models, but the
boards differ: the 5G model adds the modem on PCIe1. The common part is
a dtsi that both models include.

[1] https://lore.kernel.org/all/20261127-arm-smmu-qcom-sm8350-mdss-v2-1-dad015f87aa2@fromdisposition.org/
[2] https://lore.kernel.org/all/20260608-sm8350-wifi-v2-0-efb68f1ff04c@oss.qualcomm.com/

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
Demeter Barna (4):
      dt-bindings: vendor-prefixes: Add Razer
      dt-bindings: arm: qcom: Document Razer Edge
      arm64: dts: qcom: Add Razer Edge 5G
      arm64: dts: qcom: Add Razer Edge Wi-Fi

 Documentation/devicetree/bindings/arm/qcom.yaml    |   2 +
 .../devicetree/bindings/vendor-prefixes.yaml       |   2 +
 arch/arm64/boot/dts/qcom/Makefile                  |   2 +
 .../arm64/boot/dts/qcom/sm8350-razer-nicole-5g.dts |  57 ++
 .../boot/dts/qcom/sm8350-razer-nicole-wifi.dts     |  13 +
 arch/arm64/boot/dts/qcom/sm8350-razer-nicole.dtsi  | 922 +++++++++++++++++++++
 6 files changed, 998 insertions(+)
---
base-commit: e5aad2bdbbee783611d32599f89cea3f12f9593d
change-id: 20261130-razer-edge-2b154814b6ab

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

