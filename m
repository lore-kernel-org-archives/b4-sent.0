From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 12:50:28 +0100
Subject: [PATCH 1/2] arm64: dts: qcom: sdm845-google: Fix battery minimum
 design voltage
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-sdm845-battery-min-voltage-fixes-v1-1-5146981795fd@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2341; i=david@ixit.cz;
 h=from:subject:message-id; bh=hdDFO5j7B1y6rg/r4OyOV0gMXwcfz+eVizpB+yWs/Gw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrF+8EErDU1Tmj8Hq0nOb88RBnta584ltLrOaWy
 TPBEkEgKHaJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxfvBAAKCRBgAj/E00kg
 cshqD/98T+cJyzh0yXxOI6MDsGjWqieJPzP/Y04ZPVLluWE/FGs7kShMZyiTbJsgVMixmY17DY5
 gZee+qXIth+BBBarMnxoyRbXBB2Tjhen8JX+mvyGa2yg22LOGPhU2noKhXLRDEY73OIej9G4bUk
 YQj5mEqqutSU1rys0QBkbnESwOo511YdnupZ3ij62QEmyCMjpf5/aAGdOIw3p+YZ0Hw4w6smvyk
 6SvDL9VHp3UsSgvIFlxd/6WfK3mn2HclhG21UkLIXBhPOEduQYUZlOMghDgVBPDMpi8s6bKKwFn
 CakND4Zph6cYdCRP5rvwPkAi3t2KGJRI46IXSkQ0qx68HRDxEnbnVwmDkJWHBIiQc2S0ZpAITxu
 2RdrS/+ucQu3adoRK50YNFz4yaTpFpFqbrlBoYnb6YDzMyLGD7rMqxM8dBiTc4Z+/K4lc8rRbM2
 cABecCpK1xVfYmL05g+lt6ABtAVHkNF4O0kcFnFnal3sCU2psn40zT0EQLqQDTUi+89j2wK+2o1
 mKIbM2UbHE/P2MxVbU4sX31tbDLu9P5kkqgZ2ETMohFp+yiPu4sowTfl+iyoSb8hvAuLUhxGC5D
 Qo1d/k52nTI4In0/umRG504jAt1YKo48SE5MDhX7ZPLc3sRPwXCz5qtRAun5qvgF1rPq2UB8hKh
 6LESTpGVBjxfyaQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Google Pixel 3 (blueline) and Pixel 3 XL (crosshatch) downstream
battery definitions configure the PMI8998 fuel gauge cutoff voltage to
3.3 V (qcom,fg-cutoff-voltage = <3300>). Setting
voltage-min-design-microvolt to 3.6 V causes fuel gauge drivers that
program cutoff thresholds from simple-battery to prematurely report 0%
capacity and trigger low-battery shutdown well before the cell is
drained.

Update voltage-min-design-microvolt to 3300000 uV on both boards same as
vendor does. Vendor critical empty voltage is 2.6 V, so we're very safe
here.

Fixes: a678adbf2d22 ("arm64: dts: qcom: Add support for Pixel 3 and Pixel 3 XL")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts   | 2 +-
 arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
index a000c75494f1c..9e811a4226905 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
@@ -6,17 +6,17 @@
 
 / {
 	model = "Google Pixel 3";
 	compatible = "google,blueline", "qcom,sdm845";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <2970000>;
-	voltage-min-design-microvolt = <3600000>;
+	voltage-min-design-microvolt = <3300000>;
 	voltage-max-design-microvolt = <4400000>;
 };
 
 &framebuffer0 {
 	width = <1080>;
 	height = <2160>;
 	stride = <(1080 * 4)>;
 };
diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
index 2a81ca1d00b1b..5a18290c7787e 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
@@ -6,17 +6,17 @@
 
 / {
 	model = "Google Pixel 3 XL";
 	compatible = "google,crosshatch", "qcom,sdm845";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <3480000>;
-	voltage-min-design-microvolt = <3600000>;
+	voltage-min-design-microvolt = <3300000>;
 	voltage-max-design-microvolt = <4400000>;
 };
 
 &dispcc {
 	/* Disable for now so simple-framebuffer continues working */
 	status = "disabled";
 };
 

-- 
2.55.0

