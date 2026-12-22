From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Tue, 22 Dec 2026 11:16:16 +0300
Subject: [PATCH 3/9] dt-bindings: i2c: qcom-cci: Document MSM8952
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-msm8952-camss-support-v1-3-a709c141d393@mainlining.org>
References: <20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org>
In-Reply-To: <20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Robert Foss <rfoss@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-i2c@vger.kernel.org, 
 phone-devel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Muzaffer Kadir <muzafferkadir@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797927403; l=1130;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=/QhCvQkyWj2/iYrx75cyQnZ51U0kzTaE2o+p+TTIMQ0=;
 b=gqqOmXunSaLzJB7yc+qf2oOryvj+oJAy09rWnsMRvnlcN5t8ylb1BjttojzSVq/MjiKknImAr
 ZyVF3HqRNnSBzV9njXrUPx02DGJAl4HInD3k680QRvnJkIPZ0J2hNhd
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Qualcomm MSM8952 SoC compatible to the CCI device tree bindings,
MSM8952 CCI is compatible with CCI v2 found on MSM8996 and MSM8953.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
index fb076c82d93d..ed1a1089b580 100644
--- a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
+++ b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
@@ -30,6 +30,7 @@ properties:
               - qcom,hawi-cci
               - qcom,kaanapali-cci
               - qcom,milos-cci
+              - qcom,msm8952-cci
               - qcom,qcm2290-cci
               - qcom,qcs8300-cci
               - qcom,sa8775p-cci
@@ -168,6 +169,7 @@ allOf:
             - contains:
                 enum:
                   - qcom,msm8916-cci
+                  - qcom,msm8952-cci
                   - qcom,msm8953-cci
 
             - const: qcom,msm8996-cci

-- 
2.56.1

