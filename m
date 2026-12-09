From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Wed, 09 Dec 2026 20:34:37 +0100
Subject: [PATCH v2 6/6] arm64: dts: qcom: sm8550-samsung-gts9wifi: Add
 battery fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-gts9wifi-followups-v2-6-c40f0d970149@dxdmail.cc>
References: <20261209-b4-gts9wifi-followups-v2-0-c40f0d970149@dxdmail.cc>
In-Reply-To: <20261209-b4-gts9wifi-followups-v2-0-c40f0d970149@dxdmail.cc>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796844874; l=1359;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=juMOwwH8mdSNrUBN+ohaRD+Zjl0qOCDCDKaAtLxyuxI=;
 b=/RizyaD+4J2QL/NYKxGI1fLK4mYWkWlbB2kZfVUtGvpTVujP+aT4y0loqsTaok7gzwFCShtRB
 Q2rzRxcCVzpDLmHCpWoidLB0PE6gdfcyGQaOZj20/weLiqRyRdw5AwW
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the Silicon Mitus SM5714 fuel gauge on I2C hub 8 and the
built-in 8400 mAh battery it monitors. The battery's full-charge
voltage and over-voltage limit are from the vendor device tree.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 8281649c44b4..4416d481eb76 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -31,6 +31,14 @@ aliases {
 		serial1 = &uart14;
 	};
 
+	battery: battery {
+		compatible = "simple-battery";
+		device-chemistry = "lithium-ion";
+		charge-full-design-microamp-hours = <8400000>;
+		over-voltage-threshold-microvolt = <4520000>;
+		voltage-max-design-microvolt = <4440000>;
+	};
+
 	chosen {
 		#address-cells = <2>;
 		#size-cells = <2>;
@@ -604,6 +612,18 @@ cirrus,gpio-ctrl2 {
 	};
 };
 
+&i2c_hub_8 {
+	clock-frequency = <400000>;
+
+	status = "okay";
+
+	fuel-gauge@71 {
+		compatible = "siliconmitus,sm5714-fuel-gauge";
+		reg = <0x71>;
+		monitored-battery = <&battery>;
+	};
+};
+
 &i2c_master_hub_0 {
 	status = "okay";
 };

-- 
2.56.1

