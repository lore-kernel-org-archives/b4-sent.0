From: Devon Openheim <devopenm@proton.me>
Date: Fri, 18 Dec 2026 09:16:27 +0100
Subject: [PATCH v3 1/2] dt-bindings: remoteproc: qcom,adsp: Add MSM8937
 ADSP compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-msm8937-adsp-v3-1-624d4f97261d@proton.me>
References: <20261218-msm8937-adsp-v3-0-624d4f97261d@proton.me>
In-Reply-To: <20261218-msm8937-adsp-v3-0-624d4f97261d@proton.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797581787; l=1803;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=Bl45xj5yPElEo8ym0TnBtPazHeq49anhfa1vN7vUOjY=;
 b=SLGS/90VKfLaX+JDTAlhy3UjFJlgIauJ74gBYBmNpy5miQ6Q4RnPU5jXhQ7I1hWwy8hIWAb3W
 YZvL8ZpwtsVDcdZK7lXI2JU4IC849biGKng1f4oqvEKVkOwVe3qcmet
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a fallback compatible for MSM8937 ADSP, with
qcom,msm8937-adsp-pil falling back to qcom,msm8953-adsp-pil.
The existing CX power-domains and qcom,qmp conditionals already
match via qcom,msm8953-adsp-pil, so they need no MSM8937 entry.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 .../devicetree/bindings/remoteproc/qcom,adsp.yaml  | 30 ++++++++++++----------
 1 file changed, 17 insertions(+), 13 deletions(-)

diff --git a/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml b/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
index 7e8ecae8e..527bf38fe 100644
--- a/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
+++ b/Documentation/devicetree/bindings/remoteproc/qcom,adsp.yaml
@@ -15,19 +15,23 @@ description:
 
 properties:
   compatible:
-    enum:
-      - qcom,msm8226-adsp-pil
-      - qcom,msm8953-adsp-pil
-      - qcom,msm8974-adsp-pil
-      - qcom,msm8996-adsp-pil
-      - qcom,msm8996-slpi-pil
-      - qcom,msm8998-adsp-pas
-      - qcom,msm8998-slpi-pas
-      - qcom,sdm660-adsp-pas
-      - qcom,sdm660-cdsp-pas
-      - qcom,sdm845-adsp-pas
-      - qcom,sdm845-cdsp-pas
-      - qcom,sdm845-slpi-pas
+    oneOf:
+      - enum:
+          - qcom,msm8226-adsp-pil
+          - qcom,msm8953-adsp-pil
+          - qcom,msm8974-adsp-pil
+          - qcom,msm8996-adsp-pil
+          - qcom,msm8996-slpi-pil
+          - qcom,msm8998-adsp-pas
+          - qcom,msm8998-slpi-pas
+          - qcom,sdm660-adsp-pas
+          - qcom,sdm660-cdsp-pas
+          - qcom,sdm845-adsp-pas
+          - qcom,sdm845-cdsp-pas
+          - qcom,sdm845-slpi-pas
+      - items:
+          - const: qcom,msm8937-adsp-pil
+          - const: qcom,msm8953-adsp-pil
 
   reg:
     maxItems: 1

-- 
2.56.1

