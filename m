From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:22:25 +0000
Subject: [PATCH v2 3/3] arm64: dts: qcom: sdm845-oneplus: Mark the
 touchscreen as a wakeup source
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-rmi4-wakeup-v2-3-a8e05f66d2ff@enser.io>
References: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
In-Reply-To: <20261224-b4-rmi4-wakeup-v2-0-a8e05f66d2ff@enser.io>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Matthias Schiffer <matthias.schiffer@ew.tq-group.com>, 
 Vincent Huang <vincent.huang@tw.synaptics.com>, 
 Abel Vesa <abelvesa@kernel.org>, Casey Connolly <casey.connolly@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Roman Vivchar <rva333@protonmail.com>, linux-input@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082543; l=1106;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=vYA4X6Er765ulP26zhJ8XymqqvcSRaTOl17go0nl5gg=;
 b=/QVH6vjfqzDMqvzRRtYwunY+brLTbxdg99h79bO/NVb/x7YZLOG9ZCBVOX245FwACt7faiblR
 zNlTpfGc0VCAZw244dSCzY8LuggRsev3XMETK1jvq/flz+h9QO8cYzd
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The touchscreen on the OnePlus 6 and 6T is not marked as a wakeup
source, so its attention interrupt is not armed for wakeup in system
suspend and a touch cannot wake the phone from s2idle. Mark it as one.

This depends on "Input: synaptics-rmi4 - keep supplies on in suspend if
wakeup is enabled": without that change rmi_i2c cuts the touchscreen
supplies in suspend, which raises an attention interrupt and ends every
s2idle within seconds.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
index a42beda06570..45fb58e7d04f 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
@@ -533,6 +533,8 @@ synaptics-rmi4-i2c@20 {
 		vdd-supply = <&vreg_l28a_3p0>;
 		vio-supply = <&ts_1p8_supply>;
 
+		wakeup-source;
+
 		syna,reset-delay-ms = <200>;
 		syna,startup-delay-ms = <200>;
 

-- 
2.56.1

