From: David Heidelberg <david@ixit.cz>
Date: Fri, 01 Jan 2027 00:45:52 +0100
Subject: [PATCH 3/3] arm64: dts: qcom: sm8150-kumano: Complete NFC
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-full-compatible-v1-3-346f70ac4091@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1158; i=david@ixit.cz;
 h=from:subject:message-id; bh=DFW+JsZaQ+DnPSreuocdkCBMS82fXPEXQ1iug8V6+dI=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrNuk26miTABBjBvOv2zJS4KmxY1RNSfwGQd6yf
 rugD7zNE0KJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCazbpNgAKCRBgAj/E00kg
 co1/D/9XPgE39v6sRegn1XghVEL6S00tcKVYrz0RZ9rxqnT6cqRtYp6Fp56b2unTAfb5EuhcYAb
 Gc1q5l5uSWLC9jHR/CXBAz/YEDea57PdZWNXKk02JUdPaiOJV4U8Wyeh7RTvea6oN1phoW/04EE
 eNFrUQpqJancqKbZFnVwdqOkFowprLnvfVgHEAHIXe3XcUzApFrRQIdvfChSb123PGibvBw942h
 0eJYTGUhEeRbgPjDfXM4sMRjmWNsYH258wj9NjdBcHgdtmpqFFltwE0479mnxHW6iiB8IIHtcQo
 1r+2m4yA5lhnESlvTho2FNwTIl4bFZ0mbcGC9flxbxJVNG+cALDnyemk3+gl+1KoR+A5oAfmXat
 w4AxmazkSAdJxBY8p7/qwfNZG0YmuHVjlTbzsxW0PTnnfKmIeH52B+WDiEvSSPK9KGxZIuxwg41
 ZRby88JHW779eR1rHGh0iaS05xk5YcA6oMXSvw9HlMdAtSFROG/whlxic0F/iZGrI7p9+gNI6oi
 6k1SZ+FOVEa0kZ9ARjTAUTDIm+IknU+JsW0WhjjX7uXy/85iMHkJJMN9XwJ+46PUjao+WtxVC3z
 SMR0uqXiywVFi+cZtoBGF/uRKRNoySsS5QwbLmg/8RxdvGcTdIDeHRaovoS5mb5fjBPJIxPea1t
 IRCzXUxBKZ9dVAQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add missing PN557 device compatible.

Link: https://github.com/sonyxperiadev/device-sony-kumano/pull/30
Fixes: 6cef82a8a7d9 ("arm64: dts: qcom: sm8150-kumano: Add NXP PN553 NFC")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi b/arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi
index 6c2e2bf869d0d..002911c7ab0bb 100644
--- a/arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8150-sony-xperia-kumano.dtsi
@@ -488,17 +488,18 @@ vreg_l11c_3p3: ldo11 {
 &i2c4 {
 	status = "okay";
 
 	/* Qcom SMB1355 @ c */
 	/* Qcom SMB1390 @ 10 */
 	/* Qcom FSA4480 USB-C audio switch @ 43 */
 
 	nfc@28 {
-		compatible = "nxp,nxp-nci-i2c";
+		compatible = "nxp,pn557",
+			     "nxp,nxp-nci-i2c";
 		reg = <0x28>;
 
 		interrupt-parent = <&tlmm>;
 		interrupts = <47 IRQ_TYPE_EDGE_RISING>;
 
 		enable-gpios = <&tlmm 41 GPIO_ACTIVE_HIGH>;
 		firmware-gpios = <&tlmm 48 GPIO_ACTIVE_HIGH>;
 	};

-- 
2.55.0

