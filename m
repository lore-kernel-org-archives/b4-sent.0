From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 12:36:40 +0100
Subject: [PATCH 4/4] arm64: dts: qcom: x1e80100-romulus: Add the
 DisplayPort audio links
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-x1-laptop-audio-v1-4-d0b2b8b3a38d@pm.me>
References: <20261201-qcom-x1-laptop-audio-v1-0-d0b2b8b3a38d@pm.me>
In-Reply-To: <20261201-qcom-x1-laptop-audio-v1-0-d0b2b8b3a38d@pm.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796124997; l=1541;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=J5opTB7zEpX2rf7Vsw6Kg8AgW3WxlYPS3vopI6e16Sw=;
 b=49TQjmUNVcAeD5EunJcNkUyAW1wBx8hGr1807KHHox82Wt7l+dLXDmDl+iDKcB1sxpi8L5Wyq
 AXpE3EqH3XmC8IqbmyhN1TVWOeyGCWtJwSVr4RWgliAXJkSYnpTEn4o
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Surface Laptop 7 enables the DisplayPort controllers behind its two
USB-C ports, but its sound card has no link to them, so a monitor gets
no sound. Add a playback link from each controller to the audio DSP,
as the ThinkPad T14s's tree does. The laptop's topology in
linux-firmware, X1E80100-Romulus-tplg.bin, is built from the T14s's
and has the DisplayPort graphs.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 .../boot/dts/qcom/x1e80100-microsoft-romulus.dtsi  | 32 ++++++++++++++++++++++
 1 file changed, 32 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/x1e80100-microsoft-romulus.dtsi b/arch/arm64/boot/dts/qcom/x1e80100-microsoft-romulus.dtsi
index 9f45ad930..ef5f3578a 100644
--- a/arch/arm64/boot/dts/qcom/x1e80100-microsoft-romulus.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1e80100-microsoft-romulus.dtsi
@@ -381,6 +381,38 @@ sound {
 				"VA DMIC1", "VA MIC BIAS3",
 				"TX SWR_INPUT1", "ADC2_OUTPUT";
 
+		displayport-0-dai-link {
+			link-name = "DisplayPort0 Playback";
+
+			codec {
+				sound-dai = <&mdss_dp0>;
+			};
+
+			cpu {
+				sound-dai = <&q6apmbedai DISPLAY_PORT_RX_0>;
+			};
+
+			platform {
+				sound-dai = <&q6apm>;
+			};
+		};
+
+		displayport-1-dai-link {
+			link-name = "DisplayPort1 Playback";
+
+			codec {
+				sound-dai = <&mdss_dp1>;
+			};
+
+			cpu {
+				sound-dai = <&q6apmbedai DISPLAY_PORT_RX_1>;
+			};
+
+			platform {
+				sound-dai = <&q6apm>;
+			};
+		};
+
 		va-dai-link {
 			link-name = "VA Capture";
 

-- 
2.56.0

