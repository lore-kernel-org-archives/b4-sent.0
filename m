From: David Heidelberg <david@ixit.cz>
Date: Thu, 03 Dec 2026 20:53:16 +0100
Subject: [PATCH v4 1/3] dt-bindings: remoteproc: qcom,msm8996-mss-pil:
 Document google,require-socinfo
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-modemsmem-v4-1-49279fa61909@ixit.cz>
References: <20261203-modemsmem-v4-0-49279fa61909@ixit.cz>
In-Reply-To: <20261203-modemsmem-v4-0-49279fa61909@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sibi Sankar <sibi.sankar@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Miro Mraz <mraz.miro@seznam.cz>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Richard Acayan <mailingradian@gmail.com>, linux-arm-msm@vger.kernel.org, 
 linux-remoteproc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2196; i=david@ixit.cz;
 h=from:subject:message-id; bh=Gd+wxZvE1Gh6I3FQ3Pt+X8/t0pHNjk57uj+ERPriJRs=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrEcitjI6c/wziR/W/1Qrc51VP1p5QJ/xsG+zOI
 lD7xJgcM56JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxHIrQAKCRBgAj/E00kg
 cmbhD/9wMZ7ttyrZTLvRd2Anhsk7QxJsE/NKQIZnijbtRIEFqyzXff2G/95Hcvuqbl3dnOVNZSC
 BGzzKQzOywdt4lFrBB0uAFJ/jaigRypJsyKF91ZkSJ+g0YpIPON3vMCnnMbtwjs8ClBn9QMO1td
 MEvnMztFpNm6rHGsrtPAhfHPU+Q0jDApOMqI2y12JlwNOOG+pDWU/DGcU99tA5E51YLupJq3ot3
 5wCLrPsAe+iyXX9KDu3/7yfCrCUlSTcrEdEr0vcRmNpm11q+URNxbgsA7GsJ8lqkruxrfgKOLAn
 64FwpRe05bEBJqqhaZauEhbVqih7dydn5Tu6YFsILEZgFXrO2rPHm+IggfBXs2i77WRQXz3jrqg
 cL9UBZ+V2hy+GQtNmCRH0nnj+kSK7jmbEiSEKI1shb+dSCC0O5aGJ4YMs4pyDpGpw+29fgypD09
 NpD5HPk2EevgSa5dZr/mP+zQDjAB1FYcGw2f2SkyndmGQgJiiw1Q41PojEyF3YfNAiXTi+NXPTf
 m8xa8cYSGvS8CUNC8102pQVoEwcGuv4EBc8cXPCormEwl07CBZe/jwpsdhYJjHgWDndqYRwPRm/
 LuErjMKTISkCUSFNeYjKrk6uPbC5RQJ+/dlBjm6XAEWR29EwEBMejeAdXUVudNRL+5dHWv2Ecqu
 issVmk+7LS5a0xQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The modem firmware on Google Pixel boards (Pixel 3 through Pixel 5a)
expects the application processor to publish the SoC platform type,
subtype and revision in the first vendor-reserved SMEM item before the
modem is started. Represent that requirement as a boolean property on
the MSS remoteproc node so the MSS driver can publish the data before
booting the modem, instead of carrying a separate node and driver for
it.

This patch was written with assistance from a large language model.

Reviewed-by: Rob Herring (Arm) <robh@kernel.org>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../devicetree/bindings/remoteproc/qcom,msm8996-mss-pil.yaml     | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/Documentation/devicetree/bindings/remoteproc/qcom,msm8996-mss-pil.yaml b/Documentation/devicetree/bindings/remoteproc/qcom,msm8996-mss-pil.yaml
index 4a1b439f985e3..ecc6782a92245 100644
--- a/Documentation/devicetree/bindings/remoteproc/qcom,msm8996-mss-pil.yaml
+++ b/Documentation/devicetree/bindings/remoteproc/qcom,msm8996-mss-pil.yaml
@@ -91,16 +91,25 @@ properties:
       - const: mss_restart
       - const: pdc_reset # only valid for qcom,sdm845-mss-pil
     minItems: 1
 
   qcom,qmp:
     $ref: /schemas/types.yaml#/definitions/phandle
     description: Reference to the AOSS side-channel message RAM.
 
+  google,require-socinfo:
+    type: boolean
+    description:
+      The modem firmware on Google Pixel boards (Pixel 3 through Pixel 5a)
+      expects the application processor to publish the SoC platform type,
+      subtype and revision in the first vendor-reserved SMEM item (item 134)
+      before the modem is started. When present, the MSS driver fills that
+      item from the socinfo SMEM data before booting the modem.
+
   qcom,smem-states:
     $ref: /schemas/types.yaml#/definitions/phandle-array
     description: States used by the AP to signal the Hexagon core
     items:
       - description: Stop modem
         items:
           - description: Phandle to the Shared Memory Point 2 Point or Shared
               Memory Manager device handling the communication with a remote

-- 
2.55.0

