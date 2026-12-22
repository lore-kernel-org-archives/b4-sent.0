From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Tue, 22 Dec 2026 11:16:14 +0300
Subject: [PATCH 1/9] dt-bindings: i2c: qcom-cci: Document opp table
 properties
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-msm8952-camss-support-v1-1-a709c141d393@mainlining.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797927403; l=860;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=hxx5dWb4l6q03GjOSEzuROq4dW1TNXqh3ru5OL80tIM=;
 b=zdSjiv5X5A/aMews4n9Z5+nWQpPCpEXup4XfucARqcO8Ml2QcwDNc6Xe4LpyltmPsFdRt2GVB
 0Z0dvTu+pJEDt5JuQF6H/G8yuF87YhGAnvkWHcT2ifK0TEyoVX7ZBN1
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CCI support for opp tables were added in this commit:
commit fa1eb3af12fa ("i2c: qcom-cci: Enforce the required CCI clock rate")

But wasn't documented. Document it so we can use operating-points
on cci.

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

