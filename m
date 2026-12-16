From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v3 0/2] arm64: dts: qcom: Add initial OnePlus Pad 3 support
Date: Thu, 17 Dec 2026 00:52:47 +0100
Message-Id: <20261217-arm64-dts-sm8750-oneplus-erhai-v3-0-c98051420bc8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAE8kI2sC/42Oyw6CMBBFf8V07Zh2Snm48j+MiwID1AAlLTQaw
 r8LuGGny5PcnHNn5skZ8ux6mpmjYLyx/QryfGJFo/uawJQrM+QYC+QxaNfFEZSjB9+lieJgexr
 ayQO5RhsoMi3zrIqUEpKtksFRZV574P74sp/yJxXjZt0WjfGjde/9QRDb7u9YEMBBYYUok0xiq
 m51p017KWzHtljAoy75qcNVRxlXhKkWqUqOumVZPqApDbgtAQAA
X-Change-ID: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797465167; l=2309;
 i=gollusciolorenzo@gmail.com; h=from:subject:message-id;
 bh=sB6X4AmqUXnjqmLgMpqTAk1p7LgRVirLeNihyn0FHz4=;
 b=3NseBdugLN1T2zyd6VWHtmr8kOPpLj79FqP9oo6hbxGvs8wyIJ6QJd+LksJc0q9JW/O11yHSi
 vHBxAcwzCBUAj4xhY+KDyM3kOGeB8fVrEXj7L4bWpeUDABFfS9LO6Vv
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
WCD9395 USBSS, PMIC GLINK), ADSP remoteproc, PMK8550 VADC channels, and
UART7 console. Display panel, touchscreen, cameras, wireless, and audio
speakers will follow in separate series once their driver bindings land
upstream.

Validated with dt_binding_check and dtbs_check (W=1) and hardware-tested
on OnePlus Pad 3.

AI assistance was used during the initial audit and patch prep; all
changes and hardware tests were reviewed and verified manually.

Changes in v3:
- Document the firmware-reserved NFC eSE GPIOs (Konrad Dybcio). The
  stock devcfg image maps the eSE SPI device to QUP1 SE1 (GPIOs 36-39)
  and identifies GPIO 74 as nfc_secure_io.
- Collect Krzysztof's Acked-by on patch 1.
- Rebase onto next-20261216.
- Link to v2: https://patch.msgid.link/20261207-arm64-dts-sm8750-oneplus-erhai-v2-0-e905e28a1857@gmail.com

Changes in v2:
- Leave &iris disabled because only the device-specific vpu35_4v.mbn
  firmware is hardware-tested and the generic vpu35_p4.mbn differs.
- Drop unused &qupv3_2 and &gpi_dma2 overrides.
- Rename vph-pwr-regulator node to regulator-vph-pwr to match
  fixed-regulator binding conventions.
- Drop unused <dt-bindings/input/gpio-keys.h> include.
- Link to v1: https://patch.msgid.link/20261206-arm64-dts-sm8750-oneplus-erhai-v1-0-52f223793285@gmail.com

Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Lorenzo Golluscio (2):
      dt-bindings: arm: qcom: Add OnePlus Pad 3
      arm64: dts: qcom: Add OnePlus Pad 3

 Documentation/devicetree/bindings/arm/qcom.yaml   |   1 +
 arch/arm64/boot/dts/qcom/Makefile                 |   1 +
 arch/arm64/boot/dts/qcom/sm8750-oneplus-erhai.dts | 590 ++++++++++++++++++++++
 3 files changed, 592 insertions(+)
---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

