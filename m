From: Manivannan Sadhasivam <mani@kernel.org>
Date: Tue, 01 Dec 2026 07:33:50 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Add HP OmniBook X Laptop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-omnibook-v1-1-48e94b2e4414@kernel.org>
References: <20261201-omnibook-v1-0-48e94b2e4414@kernel.org>
In-Reply-To: <20261201-omnibook-v1-0-48e94b2e4414@kernel.org>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mani@kernel.org, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=843; i=mani@kernel.org;
 h=from:subject:message-id; bh=zhFltNVO40i5fhsDxwVnzuB39a0JZXsqT5OVvaX/aAg=;
 b=kA0DAAoBVZ8R5v6RzvUByyZiAGsOalWij7bygTL2Yagg9zpRgJgNDyQPLgsunHtdtYJuvndY7
 okBMwQAAQoAHRYhBGelQyqBSMvYpFgnl1WfEeb+kc71BQJrDmpVAAoJEFWfEeb+kc710GYH/in2
 8deCEycIiujAeMuayHJJvsuXsOTm894iy22eDsMlhmyCUmzYfhlzGyQC8SDriODcSkIDGFWb2CT
 Qk2qOLmYmCqHThnS7QZIPTiW2r5dXuhXbWCEgRj3fo2cUeTrGmTzsejY5pSHt+8FGP3Pzka+hCJ
 JW3CBg2rKOxcqTeM99htDnM6QxIw/7pd3q5M/6a2JDMeAw2Q93Yj6U/OS1H1FOpJKw9f+qis96U
 6CRc3kV+9y1RskCV02Kv5mBxTSOBFph6S6wUvm+NpqSEqhSyEnXzAfLIcVxhxsGcKRftr/PyYgU
 vbfw14pwZKnGCnmZSSqUaTgsB32d48jjQkv68ZQ=
X-Developer-Key: i=mani@kernel.org; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for mani@kernel.org/default with auth_id=787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>

The HP OmniBook X Laptop 14-kr1xxx, is a laptop based on the Snapdragon X2
Plus SoC (X2P-42-100) codenamed Kalambo, which is the 6-core variant of the
Mahua SoC.

Add a compatible for the device.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index a7157795870c..798bfc3557be 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -203,6 +203,7 @@ properties:
 
       - items:
           - enum:
+              - hp,omnibook-x-14-kr1xxx
               - qcom,kalambo-crd
           - const: qcom,kalambo
 

-- 
2.43.0

