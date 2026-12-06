From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v2 0/2] arm64: dts: qcom: Add initial OnePlus Pad 3 support
Date: Mon, 07 Dec 2026 00:07:46 +0100
Message-Id: <20261207-arm64-dts-sm8750-oneplus-erhai-v2-0-e905e28a1857@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMLqFWsC/42OSw6CMBRFt2I69pn2lfJx5D4Mg1IK1FBK+oBoC
 HsXcAMOT3Jyz10Z2egssftlZdEujlwYdsDrhZlOD60FV+/MkGMqkKego08TqCcC8nmmOITBjv1
 MYGOnHZhCy6poEqWEZPvIGG3j3mfgWf6Y5uplzXSsHkbnaArxcz5YxOH9HVsEcFDYIMqskJirR
 +u1628meFZu2/YFmhH9bt4AAAA=
X-Change-ID: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796598468; l=1863;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=MpXlwsrvb3pDmdI2JOCmhpPok0nFNeFyBW1/gtGcZ7g=;
 b=a2tOsMGRR+otCJJ5f7wZA15yxaJ+7EG3AbGHUkIwXhG6RKoaLzy/MxY8povFN5jKo1KgXvlNc
 77B7Ry82MsYD327LQSRQeg0KOvZW34eWB+vhFhu1qGUf7AjLJrD6STx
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
WCD9395 USBSS, PMIC GLINK), ADSP remoteproc, PMK8550
VADC channels, and UART7 console. Display panel, touchscreen, cameras,
wireless, and audio speakers will follow in separate series once their
driver bindings land upstream.

Validated with dt_binding_check and dtbs_check (W=1) and hardware-tested
on OnePlus Pad 3.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).

---
Changes in v2:
- Leave &iris disabled because only the device-specific vpu35_4v.mbn firmware is hardware-tested and the generic vpu35_p4.mbn differs.
- Drop unused &qupv3_2 and &gpi_dma2 overrides.
- Rename vph-pwr-regulator node to regulator-vph-pwr to match fixed-regulator binding conventions.
- Drop unused <dt-bindings/input/gpio-keys.h> include.
- Link to v1: https://patch.msgid.link/20261206-arm64-dts-sm8750-oneplus-erhai-v1-0-52f223793285@gmail.com

---
Lorenzo Golluscio (2):
      dt-bindings: arm: qcom: Add OnePlus Pad 3
      arm64: dts: qcom: Add OnePlus Pad 3

 Documentation/devicetree/bindings/arm/qcom.yaml   |   1 +
 arch/arm64/boot/dts/qcom/Makefile                 |   1 +
 arch/arm64/boot/dts/qcom/sm8750-oneplus-erhai.dts | 589 ++++++++++++++++++++++
 3 files changed, 591 insertions(+)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-arm64-dts-sm8750-oneplus-erhai-c9a3b9f45513

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

