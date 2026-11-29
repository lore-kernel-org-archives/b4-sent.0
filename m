From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Subject: [PATCH v2 0/3] arm64: dts: qcom: Add Lenovo IdeaPad Slim 5x 14Q8X9
Date: Sun, 29 Nov 2026 23:01:44 +0100
Message-Id: <20261129-x1-ideapad-slim5x-v2-0-2afd9ddee194@oldschoolsolutions.biz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22OywrCMBREf6VkbSQJNlJX/od0kceNvRCbkltLt
 PTfjQV3Ls/AnJmVEWQEYpdmZRkWJExjBXVomBvMeAeOvjJTQmnRiZYXWRMwk/GcIj7awp23nfJ
 G6iACq70pQ8CyO2995QFpTvm1Tyzym/5s+o9tkVzws3MhWNDWncw1RU9uSClSis+5/qOjxTfrt
 237AC9VOKG/AAAA
X-Change-ID: 20260905-x1-ideapad-slim5x-cdb92da16f0f
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795989712; l=3911;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=V4FHdw44xfwe+w4Sy+yMPg3LSAjUHNn8jdPLK/cZEhA=;
 b=kH/1eQCY1LkFzGuC0aAYfOsyaC5ldPyoMYHD4aFlTiPK1NQN7rmCuOnKEA2U+TNfgiMOxUYtw
 qtnCqkwcpR6BqEOVWGhtHOyM1Eeam25OWzFB2bVBPKF+hKsiRxxt/u4
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add device-tree support for the Lenovo IdeaPad Slim 5 14Q8X9
(machine type 83HL) on Snapdragon X Plus X1P42100 (Purwa). In
some regions the laptop is sold as "IdeaPad Slim 5x"; the "x"
is Lenovo's Qualcomm suffix (i = Intel, a = AMD, x = Qualcomm).

Working:
- keyboard and HID-over-I2C touchpad (several vendor ICs)
- eDP (LCD PWM backlight and OLED)
- HDMI
- USB-C including DP altmode
- USB-A
- NVMe
- microSD on PCIe3
- WCN7850 Wi-Fi and Bluetooth
- lid switch
- Adreno GPU
- speakers, headphone jack, internal DMICs, DP outs
- battery / charging
- camera (on usb_2)
- fingerprint (on usb_1_ss2)

These device trees have been in use for about a year [1] and
are well tested. Bring-up started on the IdeaPad 5 2-in-1
14Q8X9 (83GH). That machine is a different design [2], closer
to the ThinkBook 16 G7 QOY (its DMI even contains an IdeaPad 5
string). 83GH will be a separate series.

Audio needs the X1E80100-LENOVO-Ideapad-5 card name, a symlink
to the T14s/Romulus topology firmware, and the alsa-ucm-conf
change already merged as [3].

Thanks to everyone who tested, especially in [1], [2] and [4].
83HL was one of the quirkier boards to bring up.

[1] https://github.com/jglathe/linux_ms_dev_kit/discussions/36
[2] https://bugs.launchpad.net/ubuntu-concept/+bug/2098124
[3] https://github.com/alsa-project/alsa-ucm-conf/pull/599
[4] https://github.com/jglathe/linux_ms_dev_kit/issues/61

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
Changes in v2:
- Rebase onto next-20261127
- 1/3: Pick up Krzysztof's Acked-by
- 3/3: &pcie3_port0: use reset-gpios instead of perst-gpios (Sashiko)
- 3/3: &usb_1_ss2: really delete the unused SS port@1 graph node with
  /delete-node/ instead of the no-op /delete-property/, and drop the
  matching port@1 of &usb_1_ss2_qmpphy (Sashiko)
- 3/3: Also delete &pmc8380_6_die_temp along with the absent PMC8380_6
  (Sashiko)
- 3/3: Add a comment why the touchpad/keyboard pinctrl is on the &i2c0
  controller node (alternative touchpads share one interrupt GPIO, same
  as on the T14s) (Sashiko)
- 3/3: Sort root nodes and label references (gpio-keys before
  hdmi-*, ...) (Konrad)
- 3/3: Drop the legacy VA DMIC0/1 -> "MIC BIAS1" routes, keep only the
  "VA MIC BIAS1" ones (Konrad)
- 3/3: Explain in a comment why vreg_l4b_1p8 stays on in suspend
  (PTN3222 eUSB2 repeaters lose their state otherwise) (Konrad)
- 3/3: Drop the empty &i2c1/&i2c3/&i2c7 PS883x placeholders, the board
  has no PS883x retimers, these were ACPI template leftovers (Konrad)
- 3/3: Drop the disabled &spi10 node (Konrad)
- 3/3: Style: newline before status and status last (&iris, &swr0,
  &usb_1_ss2, &pcie3), align gpio-reserved-ranges, drop output-low from
  TLMM pin states (Konrad)
- 3/3: Drop the unused sdc2_card_det_n pin state, fix "panel:panel"
  label spacing
- 3/3: Add the &tcsr QREF/refgen supplies now required by the
  qcom,x1e80100-tcsr binding
- Link to v1: https://lore.kernel.org/r/20260906-x1-ideapad-slim5x-v1-0-7ccffbe6bc4a@oldschoolsolutions.biz

---
Jens Glathe (3):
      dt-bindings: arm: qcom: Add Lenovo IdeaPad Slim 5 variants
      firmware: qcom: scm: Allow QSEECOM on Lenovo IdeaPad 5 models
      arm64: dts: qcom: Add Lenovo IdeaPad Slim 5x 14Q8X9

 Documentation/devicetree/bindings/arm/qcom.yaml    |    7 +
 arch/arm64/boot/dts/qcom/Makefile                  |    4 +
 .../qcom/x1p42100-lenovo-ideapad-slim5x-lcd.dts    |   30 +
 .../qcom/x1p42100-lenovo-ideapad-slim5x-oled.dts   |   19 +
 .../dts/qcom/x1p42100-lenovo-ideapad-slim5x.dtsi   | 1684 ++++++++++++++++++++
 drivers/firmware/qcom/qcom_scm.c                   |    1 +
 6 files changed, 1745 insertions(+)
---
base-commit: e5aad2bdbbee783611d32599f89cea3f12f9593d
change-id: 20260905-x1-ideapad-slim5x-cdb92da16f0f

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

