From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 21:33:34 +0100
Subject: [PATCH] arm64: dts: qcom: sdm845-oneplus: Align battery design
 values with BQ27411 OTP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-oneplus-battery-energy-v1-1-bf04c78ccf78@ixit.cz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJraRGr2JclPKDNaaQmUIkh
 LtTdfkt3ttIIRFKt2ojwRI1jqnAnCoKT58GcOyKydbWGWvOPCZM71m59TlDVkaCDCsHoLnWl85
 511OJJ0EfP7/x/fG3zu0LIX9vtO8HuXkW/noAAAA=
X-Change-ID: 20261213-oneplus-battery-energy-cee4907d6a6f
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Casey Connolly <casey.connolly@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3491; i=david@ixit.cz;
 h=from:subject:message-id; bh=b0HfgECitlViCK8p6g8O/LAq6ETcdAJfJdcxrHUCMV0=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHwElDX3VI4SZsuJKKZj7Ega9h/GlTjQUy0La3
 hyxDnQB9CuJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax8BJQAKCRBgAj/E00kg
 chsbD/9fF6rNXm8QmokO+0LXDfTbaIp8qv8P3Knt6duz3khrKlazXqxEo17Ya2aeQbEsx6RUCwQ
 wscPNMzK9pkEGPDgNQ9py7PJLPvJPeQL3zoC2IVjg6AzVA7rXElcG2Xx5Gookq/xVCDsALMpJzz
 9IMeCqf7PKrPZdiGqZHzRvUSKRygIu1qsye+2df9MuoXHOyqGjhBmd07rwFIwJqpv+3acj/P8OW
 VD0IqxdI4hBeFDJ0VkM/MjpPuASG4HpfGnRT3JeBdB/pwNy5MieH4glii7mId3K6x6Vi21p0C5b
 /v8MOyS0q4mMI9Q7xegDsXEbsT6XFnuAUjCh46/m1K8CJC7tkU+sOK3cxf45Q/gNXqZE9M/eI0s
 aSr+60EXm4DCkZOSviyAlriTTX9pyIsMtgfszEZSr1apBS/9CtaKxEga/6BymNpg0R9GrQcV+cr
 Y6OAYmLv/0D6gQgCNsDT5FsYVTDgEWtdJO+Wzj+DaWNQrYkCJi4pCbuNPcZUyRLh3zi8Iy9QdF/
 VliR5WqEUcBfn2jXXHt/wB8o/Cy8Js3tto7rrqt1xbLQVWahoZldSxGX2mwW/X6HXDxEKDKEZsD
 1OQRQanwrF/LtjYejOYPKVDs18QWeMIJw0y5m+SXUuCs87BQxBQX3VtKi7KIV5CcP/DRxk1SDwk
 3fvUDg4EbNY3P6w==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TI bq27411 fuel gauge driver expects both
charge-full-design-microamp-hours and energy-full-design-microwatt-hours
on the monitored simple-battery node, warning on boot when design energy
is missing and otherwise reprogramming the RAM-backed data memory
(Class 82 Block 0) and soft-resetting the gauge whenever DT values
differ from the chip's factory OTP configuration.

Dumping BQ27411 Data Memory Class 82 Block 0 (DeviceType 0x0421,
CHEM_ID 0x3859) over I2C on both devices shows the factory-calibrated
OTP values:
- OnePlus 6 (enchilada):  3240 mAh, 12474 mWh (3.85 V), 3200 mV terminate
- OnePlus 6T (fajita):    3640 mAh, 14014 mWh (3.85 V), 3200 mV terminate

Add energy-full-design-microwatt-hours and align
charge-full-design-microamp-hours and voltage-min-design-microvolt with
the fuel gauge's factory OTP values so bq27xxx_battery_settings()
validates cleanly without warning or overwriting the gauge RAM.

Fixes: 12dfb002ca01 ("arm64: dts: qcom: sdm845-oneplus-*: add fuel gauge")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-enchilada.dts | 5 +++--
 arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts    | 5 +++--
 2 files changed, 6 insertions(+), 4 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-enchilada.dts b/arch/arm64/boot/dts/qcom/sdm845-oneplus-enchilada.dts
index 276217f7216b5..31f06267e914d 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-enchilada.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-enchilada.dts
@@ -11,18 +11,19 @@
 / {
 	model = "OnePlus 6";
 	compatible = "oneplus,enchilada", "qcom,sdm845";
 	qcom,board-id = <8 0 17819 22>;
 
 	battery: battery {
 		compatible = "simple-battery";
 
-		charge-full-design-microamp-hours = <3300000>;
-		voltage-min-design-microvolt = <3400000>;
+		charge-full-design-microamp-hours = <3240000>;
+		energy-full-design-microwatt-hours = <12474000>;
+		voltage-min-design-microvolt = <3200000>;
 		voltage-max-design-microvolt = <4400000>;
 
 		/*
 		 * Typical designs have multiple charger ICs which can handle more
 		 * current but the OnePlus 6/T do not, hence the lower limit. This
 		 * does not apply when using the Dash Charger, however this is not
 		 * yet supported.
 		 */
diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
index e9d1a1c6ac596..c586ea838b42d 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-fajita.dts
@@ -10,18 +10,19 @@
 / {
 	model = "OnePlus 6T";
 	compatible = "oneplus,fajita", "qcom,sdm845";
 	qcom,board-id = <8 0 18801 41>;
 
 	battery: battery {
 		compatible = "simple-battery";
 
-		charge-full-design-microamp-hours = <3700000>;
-		voltage-min-design-microvolt = <3400000>;
+		charge-full-design-microamp-hours = <3640000>;
+		energy-full-design-microwatt-hours = <14014000>;
+		voltage-min-design-microvolt = <3200000>;
 		voltage-max-design-microvolt = <4400000>;
 
 		/*
 		 * Typical designs have multiple charger ICs which can handle more
 		 * current but the OnePlus 6/T do not, hence the lower limit. This
 		 * does not apply when using the Dash Charger, however this is not
 		 * yet supported.
 		 */

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-oneplus-battery-energy-cee4907d6a6f

Best regards,
--  
David Heidelberg <david@ixit.cz>

