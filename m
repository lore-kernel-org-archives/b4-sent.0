From: Erik Peterson <emcp@enser.io>
Date: Tue, 22 Dec 2026 23:42:58 +0000
Subject: [PATCH v3 3/4] ARM: dts: qcom: msm8974-hammerhead: Link the fuel
 gauge to its charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-hammerhead-imu-mount-matrix-v3-3-46aa9bf73c9d@enser.io>
References: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
In-Reply-To: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Brian Masney <masneyb@onstation.org>, 
 Luca Weiss <luca@lucaweiss.eu>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982979; l=1045;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=4ammfwOmnjJyC1z+/jI65peyX8qNTlhVO/gCKIOVjtM=;
 b=j6l60sAM+YtRh7Pc9EUOl0MvcddVB0qyYtpDZTd6Lxk2HmoBOlIzjkMxVbEdEFTzr8M7CwpcT
 HAb5ndobSCFCyMjeFDRVrVWNpOrzfPHtdl4x9sgmH36p04gi7GGtsrH
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The max17048 driver takes the battery status from the supply that feeds
the battery. The node does not name one, so the status is always Unknown.
Point it at the bq24192 charger.

This takes effect with commit d7dc0a8b2467 ("power: supply: max17040:
pass the device fwnode to the power supply core"), and is harmless
without it.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
index 04da683bd79e..06f26b604225 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
@@ -120,6 +120,7 @@ charger: bq24192@6b {
 	fuelgauge: max17048@36 {
 		compatible = "maxim,max17048";
 		reg = <0x36>;
+		power-supplies = <&charger>;
 
 		maxim,double-soc;
 		maxim,rcomp = /bits/ 8 <0x4d>;

-- 
2.56.1

