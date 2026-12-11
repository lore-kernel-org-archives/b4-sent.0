From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/3] Add MSM8937 ADSP/LPASS remoteproc and APR support
Date: Fri, 11 Dec 2026 07:22:04 +0100
Message-Id: <20261211-msm8937-adsp-v1-0-769130a489df@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMzQ5FMBBA4VeRWWuiLS5eRSyqHYzETzqIRLy7X
 pbf4pwLGD0hQxVd4PEgpmUOkHEEdjBzj4JcMKhE5VJJKSaeilL/hHG8CqsLl5apRtNlEJLVY0f
 nu6ubz7y3I9rt/4D7fgDNSgfXcAAAAA==
X-Change-ID: 20261211-msm8937-adsp-c38d4943eaf5
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796970127; l=1629;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=+wShQdF17bnd001bSdvHpifs3qJWHEtEdhgIl6CApws=;
 b=PJVgAAgLoryOcZaz5yYGThwqG8GSZjx8/iZIMVQnLiOd2a1bmRxpFoqMCyfuKKccmhI1RBffO
 S0lV4wfpXv+A3DXmBw6XVpJPBubQ8phdNhRd16mHmPbykoDwaSFj6T+
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds remoteproc and APR (audio) support for the ADSP/LPASS
Hexagon core on MSM8937, modelled on the existing MSM8953 support:

- dt-bindings: remoteproc: qcom,adsp: Add MSM8937 ADSP compatible
  (qcom,msm8937-adsp-pil, with CX power domain and no QMP, as on
  MSM8953/MSM8996)
- remoteproc: qcom_q6v5_pas: Add MSM8937 ADSP compatible
  (reusing msm8996_adsp_resource: same PAS ID, SMEM crash reason,
  CX proxy power domain and adsp.mdt firmware naming)
- arm64: dts: qcom: msm8937: Add ADSP remoteproc and APR nodes
  (lpass remoteproc with SMD edge and APR services q6core, q6afe,
  q6asm and q6adm; left disabled at the SoC level for boards to
  enable alongside adsp_mem and board-specific MI2S/sound wiring,
  e.g. Motorola Moto G5S (msm8937-motorola-montana))

Validated with dt_binding_check (remoteproc/qcom,adsp.yaml),
CHECK_DTBS=y (qcom/msm8937-xiaomi-land.dtb, zero schema warnings),
and a W=1 arm64 LLVM build of drivers/remoteproc/qcom_q6v5_pas.o.

---
Devon Openheim (3):
      dt-bindings: remoteproc: qcom,adsp: Add MSM8937 ADSP compatible
      remoteproc: qcom_q6v5_pas: Add MSM8937 ADSP compatible
      arm64: dts: qcom: msm8937: Add ADSP remoteproc and APR nodes

 .../devicetree/bindings/remoteproc/qcom,adsp.yaml  |   3 +
 arch/arm64/boot/dts/qcom/msm8937.dtsi              | 110 +++++++++++++++++++++
 drivers/remoteproc/qcom_q6v5_pas.c                 |   1 +
 3 files changed, 114 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-msm8937-adsp-c38d4943eaf5

Best regards,
--  
Devon Openheim <devopenm@proton.me>

