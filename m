From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v2 0/2] arm64: dts: qcom: sc8180x: add Camera Control
 Interface (CCI) support
Date: Mon, 07 Dec 2026 14:18:29 +0100
Message-Id: <20261207-sc8180x-cci-v2-0-8f9cb9e33cba@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0JmbU1boYAr72FYlHGEMQKmxQZDu
 Lstbl2+5P33V/DkmDycsxUcBfY8jRH0IQPs7diR4Ftk0FIbpWUpPFaqkotAZGFqtJRLc7J5BXH
 xcnTnZa9dmx/7d/sgnFMiGT37eXKf/S6o5P0vByWkILRtoaWti7q8dIPl5xGnAZpt276s4qAru
 AAAAA==
X-Change-ID: 20261207-sc8180x-cci-69cae4063a48
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, 
 Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 linux-i2c@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796649510; l=1512;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=b7X+zzW24CCAgg5edvX/sd0kCJx4v14hnuxayUT9pPQ=;
 b=cnt2l/nja3Orq2QmRVHQpPMXviqbKTaTEvleH8IsEHqHkK4l7nYWyXZ+qXIzCSRB+9iCxTzjt
 njMEBBWYDgTANzyUCWPtW/ExNI7VifzsZ+Z5Eza3xof+ikfP0oXwWBw
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the qcom,sc8180x-cci compatible under the CCI v2 Devicetree
schema and add the two disabled CCI I2C controllers (cci0 at 0x0ac4a000
and cci1 at 0x0ac4b000) along with their TLMM pin states to
sc8180x.dtsi.

camcc-sc8180x is already present in mainline sc8180x.dtsi and wires the
internal RCG parent clocks in the clock controller driver, so the CCI
nodes consume the three leaf branch clocks (camnoc_axi, cpas_ahb, and
cci).

Verified on a Microsoft Surface Pro X SQ2 (SC8180X), where CCI0 bus 0
and bus 1 connect the rear OV13858, front IR OV7251, and front RGB
OV5693 camera sensors.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v2:
- Collect Vladimir Zapolskiy's Reviewed-by on patch 1/2.
- Use bias-disable instead of bias-pull-up on default CCI pin states
  (Loic Poulain).
- Clarify in patch 2/2 commit message that CCI2 and CCI3 are omitted
  pending hardware verification.
- Link to v1: https://patch.msgid.link/20261207-sc8180x-cci-v1-0-ecab520a9597@gmail.com

---
Robert Ijtsma (2):
      dt-bindings: i2c: qcom-cci: document qcom,sc8180x-cci
      arm64: dts: qcom: sc8180x: add CCI nodes

 .../devicetree/bindings/i2c/qcom,i2c-cci.yaml      |   2 +
 arch/arm64/boot/dts/qcom/sc8180x.dtsi              | 140 +++++++++++++++++++++
 2 files changed, 142 insertions(+)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261207-sc8180x-cci-69cae4063a48

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

