From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v3 0/2] Add MSM8937 ADSP/LPASS remoteproc and APR support
Date: Fri, 18 Dec 2026 09:16:26 +0100
Message-Id: <20261218-msm8937-adsp-v3-0-624d4f97261d@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WN0Q6CIBhGX8VxHc0fSKGr3qN1gfKbtCkOjNWc7
 x7YjWvr8mzfOd9CAnqLgZyLhXiMNlg3JuCHgrS9Hu9IrUlMWMkqYAB0CINUvKbahIm2XBqhBEf
 dnUhSJo+dfW256+3L4dk8sJ1zIy96G2bn39tfhLz7k45AS1pXCniphVSmu0zezW48DkhyOrK9z
 H5klmTUlUTJZSME7OV1XT+Fhvru9wAAAA==
X-Change-ID: 20261211-msm8937-adsp-c38d4943eaf5
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Konrad Dybcio <konradybcio@kernel.org>, 
 Abel Vesa <abelvesa@kernel.org>, Manivannan Sadhasivam <mani@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797581787; l=1440;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=TNBM/JMYHDNdpHRTHq5Ts7rfAYIYgfcfGmZnSw5sTS8=;
 b=Im97PiZbFkeAgqFAkqBTcoARLp7DeUvriQBQ12gD6OZXJ3svARislRCkvO03U/oSEJYmpSZCK
 nSZLxL43Me5A2QyzyIkbdGN/qwlmlXwftEcMH4UbvoKioEN96rREkWq
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add remoteproc and APR support for the ADSP/LPASS Hexagon core on
MSM8937. The node is left disabled for boards to enable.

---
Changes in v3:
- Address Krzysztof Kozlowski review feedback: use a fallback
  compatible, with qcom,msm8937-adsp-pil falling back to
  qcom,msm8953-adsp-pil in the binding and in the DTS node, instead
  of adding a standalone qcom,msm8937-adsp-pil compatible.
- Drop the remoteproc qcom_q6v5_pas driver patch, as the existing
  qcom,msm8953-adsp-pil driver entry matches via the fallback
  compatible.
- Link to v2: https://patch.msgid.link/20261212-msm8937-adsp-v2-0-ea68e838b441@proton.me

Changes in v2:
- Fix lpass reg size to 0x4040 (Konrad Dybcio)
- Put interrupt-names one per line (Konrad Dybcio)
- Use RPMPD_VDDCX
- Shorten commit messages (Konrad Dybcio)
- Link to v1: https://patch.msgid.link/20261211-msm8937-adsp-v1-0-769130a489df@proton.me

---
Devon Openheim (2):
      dt-bindings: remoteproc: qcom,adsp: Add MSM8937 ADSP compatible
      arm64: dts: qcom: msm8937: Add ADSP remoteproc and APR nodes

 .../devicetree/bindings/remoteproc/qcom,adsp.yaml  |  30 +++---
 arch/arm64/boot/dts/qcom/msm8937.dtsi              | 113 +++++++++++++++++++++
 2 files changed, 130 insertions(+), 13 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-msm8937-adsp-c38d4943eaf5

Best regards,
--  
Devon Openheim <devopenm@proton.me>

