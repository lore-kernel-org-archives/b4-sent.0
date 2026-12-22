From: Haipeng Lin <jimmie.lin@gmail.com>
Subject: [PATCH v2 0/2] arm64: dts: qcom: Add Surface Pro 11 5G variants
Date: Mon, 21 Dec 2026 21:54:43 -0500
Message-Id: <20261221-sp11-5g-dt-v2-0-88a5dc3ecf74@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/23MQQ6CMBCF4auQWTumrUDFlfcwLAodyyRCSUsaD
 endraxd/i953w6RAlOEW7VDoMSR/VJCnSoYJ7M4QralQQnVSiU0xlVKbBzaDTthL6R0TcZ0UA5
 roCe/D+zRl544bj58DjvJ3/qXSRIF2loZ3Q4krkNzd7Ph13n0M/Q55y9tZhbOpAAAAA==
X-Change-ID: 20261207-sp11-5g-dt-90d3e274eaa9
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Dale Whinham <daleyo@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797908129; l=2236;
 i=jimmie.lin@gmail.com; s=20261011; h=from:subject:message-id;
 bh=ZeQ/vUwKSQ09lOKp3DrcZcbOi/6JokuI/rMOieqVbfs=;
 b=+x2QqS7E+8o14cBhxMX2rz8hlekn0CPIJm+9ytDD3g8gXEn6IFsqZAcHuGjV9ulFadE0Is4GH
 s8Fn5ozuo55Df6KNFHUGCo1LqemYdfoRb04hI+P+GNTzlViZtWYmOhj
X-Developer-Key: i=jimmie.lin@gmail.com; a=ed25519;
 pk=3KDRF1RQ/9A7ZUVTdRVEZnVrGltdmq1bRocsOYeXezI=
X-Endpoint-Received: by B4 Relay for jimmie.lin@gmail.com/20261011 with auth_id=1164
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add device trees for the 5G variants of the Surface Pro 11 Snapdragon,
both LCD with X1P-64-100 and OLED with X1E-80-100, which have a SDX65
modem on pcie5.

The common x1-microsoft-denali.dtsi describes the modem hardware but
leaves it disabled. Both 5G board files include the existing non-5G
board file and enables the modem hardware, pcie5, and the modem power
rail. Separate compatibles allow bootloaders that select a DTB by
hardware ID to distinguish between the 5G and non-5G variants.

The modem runs MBIM-mode firmware but use Qualcomm's generic PCI IDs.
The matching MHI configuration has been applied to mhi-next:
https://lore.kernel.org/all/20261204-mhi-sdx65-mbim-rfc-v5-1-d98d85fa2d7d@gmail.com
These device trees do not depend on it for building or booting but will
require the patch for the modem to operate MBIM and data channels,
otherwise it only enumerates on PCIe.

Feature tested on the Surface Pro 11 5G LCD model on qcom/for-next with
mhi patch above applied.

Tested-by from OLED 5G hardware are welcome, it uses the same Qualcomm
reference pins but is untested.

LLM assisted with patch drafting and testing on device.

Thanks,

---
Changes in v2:
- Drop x1-microsoft-denali-5g.dtsi. Describe the modem regulator, pcie5
  supplies and pins in x1-microsoft-denali.dtsi disabled by default,
  and only enable them from the 5G board files (Krzysztof)
- Collect Reviewed-by on the bindings patch
- Link to v1: https://lore.kernel.org/r/20261207-sp11-5g-dt-v1-0-d42a76be08b5@gmail.com

---
Haipeng Lin (2):
      dt-bindings: arm: qcom: Document Surface Pro 11 5G variants
      arm64: dts: qcom: Add Surface Pro 11 5G (LCD and OLED)

 Documentation/devicetree/bindings/arm/qcom.yaml    | 13 ++++
 arch/arm64/boot/dts/qcom/Makefile                  |  4 ++
 arch/arm64/boot/dts/qcom/x1-microsoft-denali.dtsi  | 71 ++++++++++++++++++++++
 .../dts/qcom/x1e80100-microsoft-denali-oled-5g.dts | 24 ++++++++
 .../boot/dts/qcom/x1p64100-microsoft-denali-5g.dts | 24 ++++++++
 5 files changed, 136 insertions(+)
---
base-commit: 3aacab7e565ecdd591d174b67a33e07d5da23ed5
change-id: 20261207-sp11-5g-dt-90d3e274eaa9

Best regards,
-- 
Haipeng Lin <jimmie.lin@gmail.com>

