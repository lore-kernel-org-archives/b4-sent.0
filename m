From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v4 0/3] arm64: dts: qcom: Add Motorola Moto G5S (montana)
Date: Wed, 16 Dec 2026 14:31:25 +0100
Message-Id: <20261216-b4-montana-dts-v4-0-b2dfef9bcbf0@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB2IQaz2KsVF4oztCMaSiSKId
 ze1y7f4/wDlKKzwLA6IvInKEjLqsoDh48KbUSgbrLFNZSuDvsZ5CckFh5QUHyNR23lyjTWQo2/
 kUfZ7+Or/1tVPPKTfBc7zAjHx1WVyAAAA
X-Change-ID: 20261210-b4-montana-dts-7fdd89bda620
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427894; l=3097;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=1RwNR1BHYEz80JYc1pLTdix1Yf18GFn/akve2CHOV4g=;
 b=U/6IQ0+MXr8ZG/KKrnRMctjD8SNb8KPc2DpaPuspiszyMF5HZ0A5wENMwuS3D41Y0pXygFzTl
 Z6KKF4Zqvw4Cl2Z+8n4sCwP9sf4TyjVS00jx1KaNXXjyzH0Kvnha5qg
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds baseline Device Tree support for the Motorola
Moto G5S (montana), based on the Qualcomm MSM8937 SoC.

The first patch documents the motorola,montana compatible in
qcom.yaml. The second patch adds a minimal board devicetree
enabling the PM8937 regulators, eMMC and microSD storage, the
USB peripheral controller, WCNSS WLAN, NFC, the Synaptics
touchscreen, the Lite-On light/proximity sensor and the volume
keys.

Panel, audio and modem support depend on drivers that are not
mainline yet and are intentionally omitted for now.

Thanks to Konrad Dybcio for the v1 review and Barnabás Czémán for the
v2 review.

Changes in v4:
- Move usb-role-switch from msm8937-motorola-montana.dts to msm8937.dtsi
  as a separate prerequisite patch (Konrad Dybcio)
- Drop redundant dr_mode = "otg" from &usb in
  msm8937-motorola-montana.dts (Konrad Dybcio)

Changes in v3:
- Link to v2: https://lore.kernel.org/r/20261212-b4-montana-dts-v2-0-df7648bf1c51@proton.me
- Add qcom,msm-id = <QCOM_ID_MSM8937 0x0>; (via dt-bindings/arm/qcom,ids.h)
  so the stock vendor bootloader and U-Boot can match the DTB without lk2nd.
- Change &usb dr_mode from "peripheral" to "otg" to match usb-role-switch,
  and add a blank line before status = "okay"; in &usb.

Changes in v2:
- Link to v1: https://lore.kernel.org/r/20261210-b4-montana-dts-v1-0-8a6069e1070b@proton.me
- Replace reg on simple-framebuffer with memory-region = <&framebuffer_mem>,
  drop the @90001000 unit address, and drop the invalid stdout-path =
  "framebuffer0" (verified simpledrm binds to chosen:framebuffer on hardware).
- Rename vph-pwr-regulator to regulator-vph-pwr.
- Document gpio-reserved-ranges = <0 4> with a comment (FPC1020 fingerprint
  sensor SPI on BLSP1).
- Sort &tlmm subnodes by ascending pin index.
- Replace linux,extcon-usb-gpio with gpio-usb-b-connector and usb-role-switch
  OF graph endpoints. Testing on MSM8937 confirmed that dropping extcon
  altogether prevents USB enumeration (ci_hdrc_msm skips
  HS_PHY_SESS_VLD_CTRL_EN without vbus_extcon or role_switch), whereas
  gpio-usb-b-connector + usb-role-switch enumerates cleanly and recovers
  across USB unplug/replug on v7.4-rc6 with CONFIG_USB_CONN_GPIO=y and no
  extcon devices present (note that CONFIG_USB_CONN_GPIO is currently not
  enabled in arm64 defconfig).

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (3):
      dt-bindings: arm: qcom: Document Motorola Moto G5S (montana)
      arm64: dts: qcom: msm8937: add usb-role-switch to usb
      arm64: dts: qcom: Add Motorola Moto G5S (montana)

 Documentation/devicetree/bindings/arm/qcom.yaml    |   1 +
 arch/arm64/boot/dts/qcom/Makefile                  |   1 +
 .../boot/dts/qcom/msm8937-motorola-montana.dts     | 422 +++++++++++++++++++++
 arch/arm64/boot/dts/qcom/msm8937.dtsi              |   1 +
 4 files changed, 425 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261210-b4-montana-dts-7fdd89bda620

Best regards,
--  
Devon Openheim <devopenm@proton.me>

