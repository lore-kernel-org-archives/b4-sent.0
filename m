From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 11:28:17 +0100
Subject: [PATCH 2/3] arm64: dts: qcom: sm8550-samsung-gts9wifi: Switch DMIC
 supply on demand
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-microphones-v1-2-eb9857ca21d5@dxdmail.cc>
References: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798194504; l=1568;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=HuzHu51/S5iKNgjBLk6VSU2YcnW8G6Rm69c1e5+b3po=;
 b=UP6+iM7PBvv93nPQ1MfFs3encpTRrO/anVn7XW09yuGIEq6bSIv7TaHsDEgJFRJnQpJSN2tCu
 vw181pgdK0rCTUZbq5EtlG4emqvr9PH0pkrnH83prEENa9SvkKMyXJQ
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

L10B supplies only the microphones, but it is always on, because the
audio routes to it are missing. Add them, so that it is only on while
recording, and drop regulator-always-on.

Fixes: 095234e83745 ("arm64: dts: qcom: sm8550: Add support for Samsung Galaxy Tab S9 Wi-Fi")
Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 81914e916080..d197f28d28b9 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -131,6 +131,9 @@ llcc_lpi_mem: llcc-lpi@ff800000 {
 	sound {
 		compatible = "qcom,sm8550-sndcard", "qcom,sm8450-sndcard";
 		model = "Samsung-Galaxy-Tab-S9";
+		audio-routing = "VA DMIC1", "vdd-micb",
+				"VA DMIC3", "vdd-micb",
+				"VA DMIC5", "vdd-micb";
 
 		pinctrl-0 = <&tdm0_clk_active>, <&tdm0_ws_active>,
 			    <&tdm0_din_active>, <&tdm0_dout_active>;
@@ -336,13 +339,11 @@ vreg_l9b_2p9: ldo9 {
 			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
 		};
 
-		/* DMIC bias, not switched by the VA macro driver. */
 		vreg_l10b_1p8: ldo10 {
 			regulator-name = "vreg_l10b_1p8";
 			regulator-min-microvolt = <1800000>;
 			regulator-max-microvolt = <1800000>;
 			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
-			regulator-always-on;
 		};
 
 		vreg_l15b_1p8: ldo15 {

-- 
2.56.1

