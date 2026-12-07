From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: sc8180x: add Camera Control
 Interface (CCI) support
Date: Mon, 07 Dec 2026 08:50:36 +0100
Message-Id: <20261207-sc8180x-cci-v1-0-ecab520a9597@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3eJkC0MLgwrd5ORMXTPL5MRUEwMz40QTCyWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgDDxVhRbwAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796629838; l=1149;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=/nWXuVQZO079lLVY+9fFvK2Xucq0Xdgh0fxmhsRi2f8=;
 b=Ugnf+1RZ+9F8RL2N1A4GVa+UWYIMI9qquZEUXNHMathElE2UWrg29GZrKWjYCu3W6XdIc2AHf
 semfr/d0zHGDcKvIHZDdIVi3NzyzOZKRdrSwGNoe6YoRdi3hKq8RXvM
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

