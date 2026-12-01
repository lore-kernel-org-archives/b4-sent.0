From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 12:36:37 +0100
Subject: [PATCH 1/4] arm64: dts: qcom: x1-hp-omnibook-x14: Power the DMICs
 from MIC BIAS1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-x1-laptop-audio-v1-1-d0b2b8b3a38d@pm.me>
References: <20261201-qcom-x1-laptop-audio-v1-0-d0b2b8b3a38d@pm.me>
In-Reply-To: <20261201-qcom-x1-laptop-audio-v1-0-d0b2b8b3a38d@pm.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796124997; l=1480;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=zis1M7v3J3ic0loFX7wiGgDBq/hiy/xYxR102aSp+hs=;
 b=K0IQZ8w3qWn4MO1V3fEK5GdzKyP34YDQrIYSL7gJKlooqOF/SP7RuDyY90kIZsDxrGABvau+4
 Wbky6rqupkGBtjTQxAg2rJ1n9n0S4uFpXwsEEbRowMa7zTNoBiyhbXT
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OmniBook X 14's two internal microphones are on VA DMIC0 and
DMIC1 and are powered by the WCD938x's MIC BIAS1, but the tree routes
DMIC0/1 to MIC BIAS3, as the CRD's does. DAPM then turns on the wrong
bias when the microphones are captured, so they stay unpowered and
record digital silence.

Route VA DMIC0 and DMIC1 to MIC BIAS1 and VA MIC BIAS1. With this, the
microphones record speech through the laptop's UCM profile with no
workaround, and MIC BIAS3 stays off.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi b/arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi
index 1ae68a71b..3f10a7612 100644
--- a/arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi
@@ -177,12 +177,12 @@ sound: sound {
 				"IN1_HPHL", "HPHL_OUT",
 				"IN2_HPHR", "HPHR_OUT",
 				"AMIC2", "MIC BIAS2",
-				"VA DMIC0", "MIC BIAS3",
-				"VA DMIC1", "MIC BIAS3",
+				"VA DMIC0", "MIC BIAS1",
+				"VA DMIC1", "MIC BIAS1",
 				"VA DMIC2", "MIC BIAS1",
 				"VA DMIC3", "MIC BIAS1",
-				"VA DMIC0", "VA MIC BIAS3",
-				"VA DMIC1", "VA MIC BIAS3",
+				"VA DMIC0", "VA MIC BIAS1",
+				"VA DMIC1", "VA MIC BIAS1",
 				"VA DMIC2", "VA MIC BIAS1",
 				"VA DMIC3", "VA MIC BIAS1",
 				"TX SWR_INPUT1", "ADC2_OUTPUT";

-- 
2.56.0

