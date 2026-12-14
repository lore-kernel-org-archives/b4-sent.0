From: Ishu Brar <patches@brar.si>
Date: Mon, 14 Dec 2026 17:15:03 +0530
Subject: [PATCH v2] dt-bindings: nvmem: qfprom: Add SM7250 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-qfprom-sm7250-v2-1-012810710ca3@brar.si>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNSw6CQBAFr0J67ZjpYQaNK+9hWAzQSJvwsRuJh
 nB3AdcuK6lXbwYlYVK4JDMITazcdyu4QwJlE7s7Ga5WBmddhhaDedaD9K3R9uSCNWefZojWEsY
 K1s0gVPN7793yH+ureFA5bpHNaFjHXj774YSb9689oUHjvEUK3oU0VtdCohyVIV+W5QurAmIiu
 gAAAA==
X-Change-ID: 20261015-qfprom-sm7250-84361100e1ad
To: Srinivas Kandagatla <srini@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Ishu Brar <patches@brar.si>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797248703; l=1534;
 i=patches@brar.si; h=from:subject:message-id;
 bh=o0EcYgpV9xGdUpWQETEN97VNXTKZoJ1/bzk4wTCxGO4=;
 b=C4CEjf63JxZWtDlqd9m5tsdDPfHZUbMYWjyRJNLIOiT+nqrnpfv+E+Go/G3DnUUBvnETgKKY4
 f3cgAFdKfQJCnFOtb9mNdQQe2EsOB1F3/MzJFgp5QoGEhia8dj0kVa6
X-Developer-Key: i=patches@brar.si; a=ed25519;
 pk=Ds+E23E3ntzjPzuBDyVRkOouclcNI5k75R+N42yJtCk=
X-Endpoint-Received: by B4 Relay for patches@brar.si/default with auth_id=1189
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the qcom,sm7250-qfprom compatible for the fuse block on the
Qualcomm SM7250 SoC. The Adreno 620 GPU speed bin is read from it, so
the DT needs this compatible to describe the fuses.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Ishu Brar <patches@brar.si>
---
Changes in v2:
- Rebase, Added Acked-by from Krzysztof Kozlowski.
- Link to v1: https://patch.msgid.link/20261015-qfprom-sm7250-v1-1-2401e54253ad@brar.si

To: Srinivas Kandagatla <srini@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org
Cc: devicetree@vger.kernel.org
---
 Documentation/devicetree/bindings/nvmem/qcom,qfprom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/nvmem/qcom,qfprom.yaml b/Documentation/devicetree/bindings/nvmem/qcom,qfprom.yaml
index 864291025564..1a31979b6a26 100644
--- a/Documentation/devicetree/bindings/nvmem/qcom,qfprom.yaml
+++ b/Documentation/devicetree/bindings/nvmem/qcom,qfprom.yaml
@@ -59,6 +59,7 @@ properties:
           - qcom,sm6115-qfprom
           - qcom,sm6350-qfprom
           - qcom,sm6375-qfprom
+          - qcom,sm7250-qfprom
           - qcom,sm8150-qfprom
           - qcom,sm8250-qfprom
           - qcom,sm8350-qfprom

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261015-qfprom-sm7250-84361100e1ad

Best regards,
--  
Ishu Brar <patches@brar.si>

