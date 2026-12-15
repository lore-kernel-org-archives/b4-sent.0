From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 15 Dec 2026 18:16:01 +0100
Subject: [PATCH v2 2/6] arm64: dts: qcom: sm8550-xiaomi-ishtar: Enable the
 PM8550VS PMICs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-ishtar-dts-fixes-v2-2-a5883c2ebbc4@gmail.com>
References: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
In-Reply-To: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355004; l=1340;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=SbetBIfZFHL2RhakWTgjGYHcnxZ7JXsJmDIngbqtw/g=;
 b=7Y0dBsbNMHFcI05PyxF9kj0EMEpUKk/nJhnuxVmhBLH1GxU03MwKrMJq3aKNraWMlKrVGoUAQ
 KiYXC4IJA5QAkmaOyYmuxirNbW8K/t9clcAT4VqSWw6lwo4Tfwr20JU
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The board has the four PM8550VS PMICs (C, D, E and G) whose RPMh
regulators it already describes, but their SPMI nodes stay disabled as
in pm8550vs.dtsi, so their temperature alarms and the thermal zones
that use them are not registered. Enable them, as the QRD does.

With this the temp-alarm devices on SPMI PMICs 2, 3, 4 and 6 probe and
the pm8550vs-{c,d,e,g}-thermal zones report their temperature.

Fixes: d8c28a57051b ("arm64: dts: qcom: Add Xiaomi 13 Ultra")
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
index 52aca77b494a..700fec8ae629 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts
@@ -679,6 +679,22 @@ &pm8550b_eusb2_repeater {
 	vdd3-supply = <&vreg_l5b_3p1>;
 };
 
+&pm8550vs_c {
+	status = "okay";
+};
+
+&pm8550vs_d {
+	status = "okay";
+};
+
+&pm8550vs_e {
+	status = "okay";
+};
+
+&pm8550vs_g {
+	status = "okay";
+};
+
 &pmk8550_gpios {
 	pmk8550_sleep_clk: sleep-clk-state {
 		pins = "gpio3";

-- 
2.56.1

