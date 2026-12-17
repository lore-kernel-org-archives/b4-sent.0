From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Thu, 17 Dec 2026 23:13:44 +0700
Subject: [PATCH 2/2] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: add
 DisplayPort audio
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-pocketds-additions-v1-2-f7bb09360b0a@gmail.com>
References: <20261217-pocketds-additions-v1-0-f7bb09360b0a@gmail.com>
In-Reply-To: <20261217-pocketds-additions-v1-0-f7bb09360b0a@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524024; l=928;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=DjCk7mqKs2O6GiBQYl+FKZ8Q7QSQinhlkHIFjbB0hSo=;
 b=L3T/tkHUUIP8vXJpp7WavYCzM8MK/bPQ87Ma/nxVI+r4rWcb/7Xszh7G5uI2ba87BlaUBx+SJ
 tBBLMqhG5zJDK9DwQ0+kPvi10yynSNw9J8nV91aq3GwBQz1OQMDMsMD
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the DP0 Playback link so audio follows the picture over the USB-C
DisplayPort output.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
index 044c25ef2753..e95d6dbe399f 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
@@ -234,6 +234,22 @@ platform {
 			};
 		};
 
+		dp0-dai-link {
+			link-name = "DP0 Playback";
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
 		va-dai-link {
 			link-name = "VA Capture";
 

-- 
2.56.1

