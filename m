From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:57 +0100
Subject: [PATCH 08/10] arm64: dts: qcom: sdm845-lg-judyln: Enable fuel
 gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-8-44e9c345ec53@ixit.cz>
References: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
In-Reply-To: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1010; i=david@ixit.cz;
 h=from:subject:message-id; bh=sk1pvZSrODHxprju8UfRzrGX4xamKQlIH3JaDYGrbwM=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvSgBUNST8bNQq8GW793rjuEhgk7r6A0OTaw
 NIQk97jjCmJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 cgNJD/sGy9X2irdzgIxGSmKBMK0uM/VWruCnRlByBSgH7CfZ5Gb0yRiTP3icK0pTGFgdv3Ef30v
 6M6xhWlXpHP2RfuU3o53y0gkNqOZjldD1Ul+7+f2XQB/Xbj2k6LGoyUz+csVoGwLdPqb/1sSXPf
 hyXHgF0VjK8vX874mgcZ2GiBMBh7qcI4ICN010YTxQZRfSog0v1DiU3pPHe/0ha7lzaIiHQfPo2
 RUfol5P5n5kOMdR/31njNuM8Nwb0fhht29oncf9IogyNzyiqjI7LfBPEpJrbCpVvmk3cRDiYJI5
 Bj6bA3iHIexcrsRqe0xDCY5qi8cJrqOOtlQuedcm7SozkaCHytY3f5+zuRxYZUVf6r7T7Ac1uqa
 dWyDoEnR99DDMy46ZirzxH0xKpvgd01dtuyot5VJohTyMO90Oy66MJMkSUhZ53O5IX3EKRC4GQX
 Cwit3FNE2e/MDG+h9k9x0kWdUjas/e811MbfZyEJNcBSQuzEXQ+4vNjLs6+gT37w710NB3wDBI3
 0XLo6LpdsufE4vwIfo1nOdytRgEcOYYA2JtkKAiK+Fuu3tP6aTk/N8hCu8FlxZrhMO6OVmwkWTY
 EZhzNiZcNUNpQ6B+fGBMJLx/4ydNTOq3x18B9k8c0/LlyLEK54bnq8zMshlGhkEkhhJswLilygA
 pd2GwB/rTwB25YA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the PMI8998 fuel gauge on LG G7 ThinQ (judyln) and configure
single-charger BATFET current sensing matching the board hardware.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts b/arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts
index c1c389578f4f8..a774e69c14aa5 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts
@@ -136,16 +136,24 @@ &mss_pil {
 };
 
 &pmi8998_charger {
 	monitored-battery = <&battery>;
 
 	status = "okay";
 };
 
+&pmi8998_fg {
+	monitored-battery = <&battery>;
+	power-supplies = <&pmi8998_charger>;
+	qcom,ibatt-sensing-source = "batfet";
+
+	status = "okay";
+};
+
 &slpi_pas {
 	firmware-name = "qcom/sdm845/LG/judyln/slpi.mbn";
 
 	status = "okay";
 };
 
 &tlmm {
 	thinq_key_default: thinq-key-default-state {

-- 
2.55.0

