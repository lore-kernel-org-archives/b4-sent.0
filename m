From: Demeter Barna <me@fromdisposition.org>
Subject: [PATCH v2 0/4] arm64: dts: qcom: Add Razer Edge
Date: Mon, 07 Dec 2026 23:34:27 +0000
Message-Id: <20261207-razer-edge-v2-0-f45990f9d4f9@fromdisposition.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22Oyw6CMBBFf8XM2pq28lBX/odh0ZYBxkRKZpCoh
 H+34Nblydw5984gyIQCl90MjBMJxT6B3e8gdK5vUVGdGKy2hTFHrdh9kBXW6WK9ybOTyXzhPKS
 HgbGh1ya7VT+Wp79jGFfDmuhIxsjvrW0ya+6veDJKqzKEsy0znZfOXxuOj5pkiEJjWniI3EK1L
 MsXhxUPc8AAAAA=
X-Change-ID: 20261130-razer-edge-2b154814b6ab
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796686499; l=2793;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=f54J8rncWN1BxfyJujnbPjKPPq8Hqro8qBq5J24a+H4=;
 b=5OL5KMOJIJG0JbEAcJSGy3bRw4MGCp1SwdC6osubV99+ihOCtvC52Xql0yf3IUCb38NW3qmbw
 YwutEIlLLwqDp+Iz+uk3FPjtHef2HJSA9G9ISDIhtdaAs4QFtln9g6+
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

Tested on the 5G model with next-20261207 plus [1] and [2]: display,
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
Changes in v2:
- 3/4: Extend &thermal_zones and &reserved_memory by label instead of
  redefining the nodes
- 3/4: Drop the RTC offset cell in PMK8350 SDAM 2
- 3/4: Fix the comment on the reserved GPIOs 56-59
- 3/4: Use memory-region for the simple-framebuffer
- 3/4: Sort the TLMM states by pin
- 3/4: Move usb-role-switch to &usb_1 after the SM8350 USB flattening
- 4/4: Set the model to "Razer Edge Wi-Fi"
- Rebase on next-20261207
- Link to v1: https://patch.msgid.link/20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org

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
 arch/arm64/boot/dts/qcom/sm8350-razer-nicole.dtsi  | 911 +++++++++++++++++++++
 6 files changed, 987 insertions(+)
---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261130-razer-edge-2b154814b6ab

Best regards,
--  
Demeter Barna <me@fromdisposition.org>

