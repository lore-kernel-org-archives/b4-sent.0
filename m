From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v2 0/2] arm64: dts: qcom: Add Motorola Moto G5S (montana)
Date: Sat, 12 Dec 2026 12:34:15 +0100
Message-Id: <20261212-b4-montana-dts-v2-0-df7648bf1c51@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAyA4VcZORvogky3VxEP7ZJphHXSVBFK3
 91Oj9/h/wuYJBWDqSuQ5K2mW2ygQwfz3ceboHIzkKOhp95hOOK6xeyjR86Gp4X5PAb2Azlo0TP
 Jop/f8HL9217hIXPeL1DrF/BIVEJyAAAA
X-Change-ID: 20261210-b4-montana-dts-7fdd89bda620
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797075255; l=2295;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=rrhvQMJGiNKK9MQDy1rTrGmbxr4KFhJOT5WhJTXc4dA=;
 b=ab2GhfliWp4Av3bY3F6RDtykuN1KtJLpTUDas6F64katK1zOfaPBRSHTMruucK36HsNaN9zdL
 g8fBM36lgIJDu5xkWtvUeR995PPspM4Laf7A7Jm1obQDSjOZ4IEXxLr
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

Thanks to Konrad Dybcio for the v1 review.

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
Devon Openheim (2):
      dt-bindings: arm: qcom: Document Motorola Moto G5S (montana)
      arm64: dts: qcom: Add Motorola Moto G5S (montana)

 Documentation/devicetree/bindings/arm/qcom.yaml    |   1 +
 arch/arm64/boot/dts/qcom/Makefile                  |   1 +
 .../boot/dts/qcom/msm8937-motorola-montana.dts     | 421 +++++++++++++++++++++
 3 files changed, 423 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261210-b4-montana-dts-7fdd89bda620

Best regards,
--  
Devon Openheim <devopenm@proton.me>

