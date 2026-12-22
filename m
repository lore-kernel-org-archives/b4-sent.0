From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Wed, 23 Dec 2026 00:07:56 +0300
Subject: [PATCH v2 01/10] dt-bindings: i2c: qcom-cci: Document opp table
 properties
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-msm8952-camss-support-v2-1-840b98d8183a@mainlining.org>
References: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
In-Reply-To: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=978;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=uOngobonBfoa6V2faS48eWC/JcZepyru3VSlkWcWhC4=;
 b=AXqgYJ5tzzsUvScJ9sYgMCejOhxDwrW6LtKLaJjo6YW12lbsUxkHiYUelZYzzc7i9ohIMVnQQ
 +WMJsRz3bRLBC+kZgbw8z0KsoUziBYRTyr4pjGC1ycBY29DXO+HtErY
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CCI support for opp tables was added in this commit:
commit fa1eb3af12fa ("i2c: qcom-cci: Enforce the required CCI clock rate")

CCI needs 19.2 MHz or 37.5 MHz depending on the I2C bus speed, and
each rate needs its own VDDCX level. The OPP table describes which
level goes with which rate, so the driver can request it.

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
index 6cab4c81339f..fb076c82d93d 100644
--- a/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
+++ b/Documentation/devicetree/bindings/i2c/qcom,i2c-cci.yaml
@@ -71,6 +71,10 @@ properties:
   power-domains:
     maxItems: 1
 
+  operating-points-v2: true
+  opp-table:
+    type: object
+
   reg:
     maxItems: 1
 

-- 
2.56.1

