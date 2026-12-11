From: Devon Openheim <devopenm@proton.me>
Date: Fri, 11 Dec 2026 07:22:05 +0100
Subject: [PATCH 1/3] dt-bindings: remoteproc: qcom,adsp: Add MSM8937 ADSP
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-msm8937-adsp-v1-1-769130a489df@proton.me>
References: <20261211-msm8937-adsp-v1-0-769130a489df@proton.me>
In-Reply-To: <20261211-msm8937-adsp-v1-0-769130a489df@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796970127; l=1511;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=XtpXYhXHO6fT4tbWIXRnvr2H25QhegKFcV3Hvk557dg=;
 b=a2aOQ/gdmb5p9bh7vjcNFIFueJvCec7WDkCmYxixuK5lLF+cshwfM5R4gPV0mZTDWNDJA3e0G
 8vBJCyOUU1tCZn3wyFa5vYHI2a2Z/GHcyzMvdEqoFrMmco6+uftXYmU
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSM8937 exposes an ADSP PAS remoteproc identical in binding
requirements to MSM8953/MSM8996: it uses the CX power domain and
has no QMP side-channel. Add qcom,msm8937-adsp-pil to the
compatible enum and to both conditionals (CX power-domains and
qcom,qmp: false).

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml b/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
index 7e8ecae8e..813f926bc 100644
--- a/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
+++ b/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
@@ -17,6 +17,7 @@ properties:
   compatible:
     enum:
       - qcom,msm8226-adsp-pil
+      - qcom,msm8937-adsp-pil
       - qcom,msm8953-adsp-pil
       - qcom,msm8974-adsp-pil
       - qcom,msm8996-adsp-pil
@@ -95,6 +96,7 @@ allOf:
           contains:
             enum:
               - qcom,msm8226-adsp-pil
+              - qcom,msm8937-adsp-pil
               - qcom,msm8953-adsp-pil
               - qcom,msm8974-adsp-pil
               - qcom,msm8996-adsp-pil
@@ -153,6 +155,7 @@ allOf:
           contains:
             enum:
               - qcom,msm8226-adsp-pil
+              - qcom,msm8937-adsp-pil
               - qcom,msm8953-adsp-pil
               - qcom,msm8974-adsp-pil
               - qcom,msm8996-adsp-pil

-- 
2.56.1

