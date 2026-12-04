From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Fri, 04 Dec 2026 11:27:59 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Add Xiaomi 13 Ultra
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-upstream-ishtar-dts-v1-1-b11242304cd1@gmail.com>
References: <20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com>
In-Reply-To: <20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796380080; l=804;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=v3qJ1WByC/kY8wIiRsKQGFV1Zuh9GEulG6EkQX9Ka4U=;
 b=Zfd0STLDgqUhJpRr/tHZKyH+QNC6rF3aDEycuUWpx9zuqqcSUuikUHj+jdsZu7Xhvj/cFp53i
 KeT/SvKiJFxC7JxD3I4NcuI9SIKKrJuqP11HWtFD4sWlL54ZNvh7ZuT
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the compatible for the Xiaomi 13 Ultra (codename ishtar), a
phone based on the Snapdragon 8 Gen 2 (SM8550).

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index badf99e92d32..28ca989c71aa 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1225,6 +1225,7 @@ properties:
               - samsung,gts9wifi
               - samsung,q5q
               - sony,pdx234
+              - xiaomi,ishtar
           - const: qcom,sm8550
 
       - items:

-- 
2.56.0

