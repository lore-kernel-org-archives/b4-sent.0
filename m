From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Subject: [PATCH 0/9] Add Initial support for MSM8952 camss
Date: Tue, 22 Dec 2026 11:16:13 +0300
Message-Id: <20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/0WOwW6DMBBEfwX53K3A4MRGUZX/iHIwtiFbxYZ6D
 UKK8u81DUqPI715Mw9GLqIj1hYPFt2ChGPIofoomLnpMDhAmzPjJT9UvFLgyUslOBjtiYDmaRp
 jgoNVWtRdpYTqWe5O0fW4/nkv11emuft2Jm2ynYjuZ86D6YX977XFtlZKLgD9yoUEbS1kg0swT
 DjCpJO5gWlqaW0temVMuzSb1DsivTtO+2XxvowBE+r7+/RSlVBCc9RGyvKohOzOXmO4Zy4Mn2M
 cvjZnp8mBGb3H1BbBrQl2sWTX5/MXbgUVLEEBAAA=
X-Change-ID: 20261219-msm8952-camss-support-6d9a53b1959f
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797927403; l=2578;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=lMJC6WQHTv7ILvv7j0qlW/4vnJ2hBe+P/DVghHdBUhM=;
 b=w7TMJK+TFFEEU8ieO4vwXEOMZ8+6rx+Dusl535sw5lCM5ciSIV+Byt3KC+5fCh3ATPYzjYFnB
 A17xzjuEI0MA66BrtnuB06uccxFRquEJ2O2WlNQ75fxyoITtmtvAsH9
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Tested with qcam.

This series depends on initial MSM8952 series and imx258 patch:
https://lore.kernel.org/all/20261215-msm8952-initial-support-v10-0-47ac8807958b@mainlining.org
https://lore.kernel.org/all/20261219-imx258-add-reset-gpio-patch-v3-0-73b646022b18@mainlining.org

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
Muzaffer Kadir (9):
      dt-bindings: i2c: qcom-cci: Document opp table properties
      dt-bindings: media: camss: Add MSM8952 Camss
      dt-bindings: i2c: qcom-cci: Document MSM8952 compatible
      media: qcom: camss: Fix data-lane check
      media: qcom: camss: vfe-4.1: Add support for ds write
      media: qcom: camss: vfe-vbif: Add support for settings for vbif
      media: qcom: camss: Add MSM8952 resources
      arm64: dts: qcom: msm8952: Add camss and CCI support
      arm64: dts: qcom: generalmobile-shamrock: Add support for rear camera

 .../devicetree/bindings/i2c/qcom,i2c-cci.yaml      |   6 +
 .../bindings/media/qcom,msm8952-camss.yaml         | 270 +++++++++++++++++++++
 .../dts/qcom/msm8952-generalmobile-shamrock.dts    |  89 +++++++
 arch/arm64/boot/dts/qcom/msm8952.dtsi              | 208 ++++++++++++++++
 drivers/media/platform/qcom/camss/camss-csiphy.c   |   1 +
 drivers/media/platform/qcom/camss/camss-ispif.c    |   7 +-
 drivers/media/platform/qcom/camss/camss-vfe-4-1.c  |  43 +++-
 drivers/media/platform/qcom/camss/camss-vfe-vbif.c |  12 +-
 drivers/media/platform/qcom/camss/camss-vfe.c      |   1 +
 drivers/media/platform/qcom/camss/camss-vfe.h      |  12 +
 drivers/media/platform/qcom/camss/camss.c          | 197 ++++++++++++++-
 drivers/media/platform/qcom/camss/camss.h          |   1 +
 12 files changed, 838 insertions(+), 9 deletions(-)
---
base-commit: a4dd24199129da616e98d6840b96b652bd7c2e9d
change-id: 20261219-msm8952-camss-support-6d9a53b1959f
prerequisite-change-id: 20260825-imx258-add-reset-gpio-patch-c438dd35f9cc:v4
prerequisite-patch-id: 011ba1e43e9b2ed557d5197eb532852070127bb7
prerequisite-patch-id: d390d4afec2fb84524cdfa39b3a65146e2f478cd
prerequisite-message-id: <20261215-msm8952-initial-support-v10-0-47ac8807958b@mainlining.org>
prerequisite-patch-id: 1bb2eced67a633c02bb5ff3c9d4b913879f17771
prerequisite-patch-id: c49dbfd5e58352fc4422be22c610cd7524608d08
prerequisite-patch-id: 7fc49f003018c3a4415afe8b4ede8cff2ad07a70
prerequisite-patch-id: 89573e4521ea8576ed015f8859f18b5036d3fbb4
prerequisite-patch-id: dee2a15994e1427cf5f3389ccf4c3de2c177a6fc

Best regards,
--  
Muzaffer Kadir <muzafferkadir@mainlining.org>

