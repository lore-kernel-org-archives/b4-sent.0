From: David Heidelberg <david@ixit.cz>
Date: Fri, 01 Jan 2027 00:45:51 +0100
Subject: [PATCH 2/3] arm64: dts: qcom: sm8250-sony-xperia: NFC uses PN557
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-full-compatible-v1-2-346f70ac4091@ixit.cz>
References: <20270101-full-compatible-v1-0-346f70ac4091@ixit.cz>
In-Reply-To: <20270101-full-compatible-v1-0-346f70ac4091@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Jami Kettunen <jami.kettunen@somainline.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Marijn Suijten <marijn.suijten@somainline.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1014; i=david@ixit.cz;
 h=from:subject:message-id; bh=nnlWOfQ/53YxgAUwENhf9+pKxQXIPTzijADG7j2IP0o=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrNuk1Fj8dm/OSkv7z3MyhaRovAi1AGz0mRnc8S
 ZCBLpAsKYKJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCazbpNQAKCRBgAj/E00kg
 cmVwD/9bVqzl9HNLYj5yABAz0wSrwGGDQe4rL6IRXyARdn1toBhGfsRZXswJ/tFP/VwIg5fRFWh
 5Q/e3tLv1NOXsdXy1SzibJZckNgdc58e6RxrhXf3uzjgJjILUOMK9GUkXWPF+UV1y3c0lNFKD3m
 7PzCjKFPDmfRDTiL0j7SasWgdZZycyXvsZYJsGEbgVuwqxfRsHPE1pjlYcPepMW65d5/f9qXYls
 L+3mZzkOzSv5hMZK2XhwceAGhK1OCmavag+3swkkkOXzG04ErhWSCBbubOoG43aA1LJDHYQLS5W
 hFQevq6ZO8LjJuOXus+i2DsRqdLtDqudg3pgZqhF4ngsCYEdvYJn8aNd6P0pqrVALk81KhHeXXI
 1iNT0E0EB5K1Crk7xOuFIGhpX4TG1jAPgX+ltJdVSbnw3gcSBc8rgbFZEe15BuOhGNihUoAod4E
 lnKnVN4mTWJVtvumD+eV5v/dQPUGQBjw848YDZIUo/kaEFSyYVVpfn+TsESkJUZkErj0SAybLXk
 tgBkNQdeoJZeZqvR/BIUFQpL2lR0a/tn/V3GEFi7FyybWkCasZxuQK4DJhQldlAdO3ZkzE94Iff
 XhpilUYt3ycjNaenfp2EP5g6xciafixhq2gzuNO6JAgs20mgLAB3BgP81hNqMJjtRyEfXY+kjWh
 I2Gb6wncYeH238Q==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add missing device compatible.

Fixes: 37eac5a5fe27 ("arm64: dts: qcom: sm8250-edo: Add NXP PN553 NFC")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi b/arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi
index 51c0caaf4ea12..51e01f23de3eb 100644
--- a/arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8250-sony-xperia-edo.dtsi
@@ -454,17 +454,18 @@ &gpi_dma2 {
 	status = "okay";
 };
 
 &i2c1 {
 	status = "okay";
 	clock-frequency = <400000>;
 
 	nfc@28 {
-		compatible = "nxp,nxp-nci-i2c";
+		compatible = "nxp,pn557",
+			     "nxp,nxp-nci-i2c";
 		reg = <0x28>;
 
 		interrupt-parent = <&tlmm>;
 		interrupts = <111 IRQ_TYPE_EDGE_RISING>;
 
 		enable-gpios = <&tlmm 6 GPIO_ACTIVE_HIGH>;
 		firmware-gpios = <&tlmm 110 GPIO_ACTIVE_HIGH>;
 	};

-- 
2.55.0

