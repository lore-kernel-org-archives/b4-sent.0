From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v2 0/3] Add MSM8937 ADSP/LPASS remoteproc and APR support
Date: Sat, 12 Dec 2026 08:05:58 +0100
Message-Id: <20261212-msm8937-adsp-v2-0-ea68e838b441@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ND3dziXAtLY3PdxJTiAt1kY4sUE0sT49TENFMloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loA5pJIL3AAAAA=
X-Change-ID: 20261211-msm8937-adsp-c38d4943eaf5
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797059158; l=1039;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=iYQFJINDTJzFM/jjpi+ZcjVgXWFHTnpZKmOq4v154bE=;
 b=sIvR28xoXrxCdlYN7EL/dAB0U15vCbUSzBgCHjlITh0PgbcWG8oZ9O3fYyepLIWKmIYkhwwdX
 WTL6SoFm0r2CAqHCyEXaUC0kYverDhQb0uW9rUDxp2DGM3af5kjVzF3
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add remoteproc and APR support for the ADSP/LPASS Hexagon core on
MSM8937. The node is left disabled for boards to enable.

---
Changes in v2:
- Fix lpass reg size to 0x4040 (Konrad Dybcio)
- Put interrupt-names one per line (Konrad Dybcio)
- Use RPMPD_VDDCX
- Shorten commit messages (Konrad Dybcio)
- Link to v1: https://lore.kernel.org/r/20261211-msm8937-adsp-v1-0-769130a489df@proton.me

---
Devon Openheim (3):
      dt-bindings: remoteproc: qcom,adsp: Add MSM8937 ADSP compatible
      remoteproc: qcom_q6v5_pas: Add MSM8937 ADSP compatible
      arm64: dts: qcom: msm8937: Add ADSP remoteproc and APR nodes

 .../devicetree/bindings/remoteproc/qcom,adsp.yaml  |   3 +
 arch/arm64/boot/dts/qcom/msm8937.dtsi              | 113 +++++++++++++++++++++
 drivers/remoteproc/qcom_q6v5_pas.c                 |   1 +
 3 files changed, 117 insertions(+)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-msm8937-adsp-c38d4943eaf5

Best regards,
--  
Devon Openheim <devopenm@proton.me>

