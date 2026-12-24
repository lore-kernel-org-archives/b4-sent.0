From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 00:31:12 +0100
Subject: [PATCH] arm64: dts: qcom: sm8550-samsung-gts9wifi: Fix UFS PHY
 supply
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-ufs-phy-supply-v1-1-cd395795714e@dxdmail.cc>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MSQqAMAxA0atI1gZsxRa9irhwSDUgWhpHxLtbX
 L7F/w8IBSaBKnkg0MHC6xKh0gT6qV1GQh6iQWfaKK0LHDcpT3aMuxP0042yez/fSMqarjCDNTa
 HWPtAjq//XDfv+wGMUxJNaQAAAA==
X-Change-ID: 20261225-gts9wifi-ufs-phy-supply-e176b56d7673
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798155072; l=1957;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=9HtKPWIa68ox6N5PfGTRN02aF8ARWKy+d6N6tw3ufnc=;
 b=fUrlSjAz7d0duaBYAB57bbGRNgZwSvJpiwYV2CFwZkwrRTLrsDZ11sTeB33ZJ/N+e2f//XpDr
 LJoJbuFrMguBfHXCBpKHgo+XYnHjUnWhqZuP0IMY1ELDS8EKV7dcA9e
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The vdda-phy supply of the UFS PHY is L1D in the vendor device tree.
The board file uses L1E, which is the PHY's QREF supply. UFS still works
because L1D is already on at boot, but Linux never enables it.

Add L1D and use it for vdda-phy.

Fixes: 095234e83745 ("arm64: dts: qcom: sm8550: Add support for Samsung Galaxy Tab S9 Wi-Fi")
Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
Tested on the tablet, including a cold boot and suspend and resume.

The display series changes the lines next to it, so git am needs -3 if
that goes in first:
https://lore.kernel.org/r/20261224-gts9wifi-enable-display-v1-0-59c9ce2acecd@dxdmail.cc
---
 arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts | 14 +++++++++++++-
 1 file changed, 13 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
index 4416d481eb76..43d7e2febec5 100644
--- a/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
+++ b/arch/arm64/boot/dts/qcom/sm8550-samsung-gts9wifi.dts
@@ -471,6 +471,18 @@ vreg_l3g_1p2: ldo3 {
 			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
 		};
 	};
+
+	regulators-4 {
+		compatible = "qcom,pm8550vs-rpmh-regulators";
+		qcom,pmic-id = "d";
+
+		vreg_l1d_0p88: ldo1 {
+			regulator-name = "vreg_l1d_0p88";
+			regulator-min-microvolt = <880000>;
+			regulator-max-microvolt = <920000>;
+			regulator-initial-mode = <RPMH_REGULATOR_MODE_HPM>;
+		};
+	};
 };
 
 /* Keep the bootloader-initialised display clocks for simple-framebuffer. */
@@ -983,7 +995,7 @@ &ufs_mem_hc {
 };
 
 &ufs_mem_phy {
-	vdda-phy-supply = <&vreg_l1e_0p88>;
+	vdda-phy-supply = <&vreg_l1d_0p88>;
 	vdda-pll-supply = <&vreg_l3e_1p2>;
 
 	status = "okay";

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261225-gts9wifi-ufs-phy-supply-e176b56d7673

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

