From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 12:50:29 +0100
Subject: [PATCH 2/2] arm64: dts: qcom: sdm845-shift-axolotl: Fix battery
 minimum design voltage
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-sdm845-battery-min-voltage-fixes-v1-2-5146981795fd@ixit.cz>
References: <20261208-sdm845-battery-min-voltage-fixes-v1-0-5146981795fd@ixit.cz>
In-Reply-To: <20261208-sdm845-battery-min-voltage-fixes-v1-0-5146981795fd@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Joel Selvaraj <foss@joelselvaraj.com>, 
 Vinod Koul <vkoul@kernel.org>, Sumit Semwal <sumit.semwal@linaro.org>, 
 Amit Pundir <amit.pundir@linaro.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Casey Tunturi <casey@samaritansolutions.net>, 
 Alexander Martinz <amartinz@shiftphones.com>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, stable@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1685; i=david@ixit.cz;
 h=from:subject:message-id; bh=bQ5sQaXsDhDZ6AmTC3oOCsA4vtPtYkQoFHPWiRNQgXk=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrF+8EcJCxuD2a0zfHPgJn9wUlFcWv/7gOYYrAy
 JlrWjQ9l2yJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxfvBAAKCRBgAj/E00kg
 cnfdEACk/qDr6jvHADlRFqLYyRrs3jGchYmyoWnJBxZy1EudkIbUoJFLjiMG0Ao1rndGY9ksbiI
 R7OVRmjWZEwdrdo61Eeu4f/eIcA350bFbK9A3yPz53ts7hm0F+hBj6vscKiZxNI2tCs95MMYKu5
 GH7rW/dmIg7reywaUvb1r/zqDh0tT7ZpA/rof5oARhDvp0KLKTTvB7rfikr17uF5f7A2iF3RnFv
 3mJJX5i/y3jga2zESykd4q3ts6LOtH+84Gw9T/mnvPZqqWBnGHSGxi0qMJJi5WcNfpgzcjSLcFI
 y4dJYt4LAf6WtEX2BhreOufkO0FC2HdMpOQrTq95XrgDP1oJebZ2PAJ0X75l0RXxhWyglSfZgfK
 RQUjJnKghV4uTRas2V0uaQ3Rg+QrZGHTxp1AXgXgzr+SdSW9YJo1EHf2e9GUMVwWUuRPtR9lMg8
 gTaDVDXOknWVTxBFr5I6LMixrnn5PFNVpsAOg9MuIsYMiMLaiW+wHyQ1g6u4kQn/JVe7DF1LoSm
 l+/YZRru2Px05xsjs3HZ8Lr/25QXaRwZoAcwSRMuEGhcZa79GQ4ayTZDKFN92zl/RVzDxxRTFT3
 p0dokPK1cwq919nzEl8m5DLGyK4hZvkHWKDGEsPGgjlbP9v1ISTMBUAkO95bLY0Zoa4vC5R0QFY
 Jnas5msKjS2xUiQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SHIFT6mq (axolotl) downstream battery configuration uses the
PMI8998 fuel gauge default cutoff voltage of 3.2 V. Setting
voltage-min-design-microvolt to 3.6 V causes fuel gauge drivers that
program cutoff thresholds from simple-battery to prematurely report 0%
capacity and trigger low-battery shutdown while substantial charge
remains.

Update voltage-min-design-microvolt to 3200000 uV to match Android
values. In the future, after careful testing and verification, we could
potentionally go even lower to 3.0 V, but let's play safe to not
accidentally shorten the battery life.

Fixes: 45882459159d ("arm64: dts: qcom: sdm845: add device tree for SHIFT6mq")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
index 7d3a81fb35a03..174830dfda2c4 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
@@ -80,17 +80,17 @@ ramoops: ramoops@b0000000 {
 			ecc-size = <0x0>;
 		};
 	};
 
 	battery: battery {
 		compatible = "simple-battery";
 
 		charge-full-design-microamp-hours = <3850000>;
-		voltage-min-design-microvolt = <3600000>;
+		voltage-min-design-microvolt = <3200000>;
 		voltage-max-design-microvolt = <4400000>;
 	};
 
 	vph_pwr: vph-pwr-regulator {
 		compatible = "regulator-fixed";
 		regulator-name = "vph_pwr";
 		regulator-min-microvolt = <3700000>;
 		regulator-max-microvolt = <3700000>;

-- 
2.55.0

