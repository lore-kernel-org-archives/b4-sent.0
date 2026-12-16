From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Wed, 16 Dec 2026 12:23:52 +0100
Subject: [PATCH v2 7/7] arm64: dts: qcom: ideacentre-mini: Fix the usb_mp
 port 1 repeater address
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-x1-ideacentre-mini-prettify-v2-7-83980f537640@oldschoolsolutions.biz>
References: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
In-Reply-To: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mostafa Saleh <smostafa@google.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797420251; l=1557;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=3CyWe/WHH0MeGgh1Kv/4vOFFYxyqv7BrV3w7XRhsn6I=;
 b=8gNOtJU3ym2OHc7m6tqYGDyYnqn2Y3MUC6kBKBe3V7gKzLJ/MfGGkQ1jDxLxiz7YI2Gmi4Tzo
 cWnK4e1MS+JA5Oy5O6bbZfMXdG/u629b6qf2vJQ1GAFyvfkNY1Y4sPf
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PTN3222 eUSB2 repeater for usb_mp port 1 is at 0x4b on i2c5, not at
0x4f as the DT says. i2cdetect on the Purwa IdeaCentre Mini shows a
PTN3222 at 0x4b and nothing at 0x4f (Linux i2c bus 1):

     0  1  2  3  4  5  6  7  8  9  a  b  c  d  e  f
40: -- -- -- -- -- -- -- UU -- -- -- 4b -- -- -- --

i2cdump of 0x47 (the other PTN3222, bound) and 0x4b is identical except
for four registers, so 0x4b is a PTN3222 too.

Fix the address and the node name. Label, reset GPIO, pinctrl and the
phys reference from usb_mp_hsphy1 stay as they were.

Tested on the Purwa IdeaCentre Mini 01Q8X10, Purwa (X1-26-100): the
repeater binds (UU at 0x4b), and a USB stick on usb_mp port 1 enumerates
and survives suspend/resume.

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
index 84aba32e99fdb..fd21fe72f8dd7 100644
--- a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
@@ -630,9 +630,9 @@ eusb3_repeater: redriver@47 {
 		pinctrl-names = "default";
 	};
 
-	eusb6_repeater: redriver@4f {
+	eusb6_repeater: redriver@4b {
 		compatible = "nxp,ptn3222";
-		reg = <0x4f>;
+		reg = <0x4b>;
 		#phy-cells = <0>;
 
 		vdd3v3-supply = <&vreg_l13b>;

-- 
2.53.0

