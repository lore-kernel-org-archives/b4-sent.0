From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Subject: [PATCH v2 00/10] Add Initial support for MSM8952 camss
Date: Wed, 23 Dec 2026 00:07:55 +0300
Message-Id: <20261223-msm8952-camss-support-v2-0-840b98d8183a@mainlining.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WQ3WrEIBBGXyV43SnRxI0uS+l7lL0wapIpa5KqG
 1KWvHvND1so9PLDz3Nm5kGC9WgDOWcP4u2EAYc+BfaSEd2pvrWAJmXCcnaijEpwwQnJGWjlQoB
 wH8fBRzgZqXhRU8llQ9Lf0dsG5437cd1zuNefVscVdjS8/bonYdxrv76kT7ZcMA7oZsYFKGMgE
 WyEdsQBRhV1B7oshDEFb6TW56lcoc6GoA7G5RiZP0fGHiOq23PoieaQQ1kpLUReSS7qd6ewv6V
 e374Ovn1bmbUKFvTgHMZz1ts5wgEWZN2swxAH/70dcKLbIvs7Y//caqLJqqpcalpSU8jij5Vcl
 2X5AbHzhgGZAQAA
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
 Muzaffer Kadir <muzafferkadir@mainlining.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797973819; l=3581;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=evj8WeYsXokh+MouFopgwN3INfwI6EuPXzsYd3BuMV8=;
 b=3P9RaCLiR5iFNRfwp1oWMAwc3qqWe3zeoCz6s4s024cft3y4aEdFYHzs5D0kANtiSS1bP+/v6
 mIhQmUGqM6qCUJ6XCrexgon2rOlNSEDSlHPQdFCeZwhx1Pd/5I+dpQk
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds initial CAMSS and CCI support for MSM8952,
along with rear camera support for the General Mobile GM 5 Plus.

The series includes:

- CCI OPP table binding support
- MSM8952 CAMSS DT bindings
- MSM8952 CAMSS hardware resources
- MSM8952 CAMSS and CCI device tree nodes
- Rear camera support for the General Mobile GM 5 Plus.

Tested with qcam.

This series depends on initial MSM8952 series and imx258 patch:
https://lore.kernel.org/all/20261215-msm8952-initial-support-v10-0-47ac8807958b@mainlining.org
https://lore.kernel.org/all/20261219-imx258-add-reset-gpio-patch-v3-0-73b646022b18@mainlining.org

Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
Changes in v2:
- Tried to improve nearly all commit messages.
- Correct CAMSS dt-binding and dtsi property ordering.
- Changed fix patch to make sure relaxing only applies to 2-phase
  csiphy.
- Added a new patch to silence the warning of cci with opp-table.
- Changed clock-lanes from 7 to 1 to make it more hw like.
- Dropped gpio35 from cam_sensor_rear_default as it is not used.
- Renamed cam_vana_rear_vreg to vreg_cam_vana_rear.
- Link to v1: https://patch.msgid.link/20261222-msm8952-camss-support-v1-0-a709c141d393@mainlining.org

---
Muzaffer Kadir (10):
      dt-bindings: i2c: qcom-cci: Document opp table properties
      i2c: qcom-cci: Check only i2c-bus nodes
      dt-bindings: media: camss: Add MSM8952 CAMSS
      dt-bindings: i2c: qcom-cci: Document MSM8952 compatible
      media: qcom: camss: Fix data-lane check
      media: qcom: camss: vfe-4.1: Add Danger/Safe write
      media: qcom: camss: Make VBIF settings SoC-specific
      media: qcom: camss: Add MSM8952 resources
      arm64: dts: qcom: msm8952: Add CAMSS and CCI support
      arm64: dts: qcom: generalmobile-shamrock: Add support for rear camera

 .../devicetree/bindings/i2c/qcom,i2c-cci.yaml      |   6 +
 .../bindings/media/qcom,msm8952-camss.yaml         | 274 +++++++++++++++++++++
 .../dts/qcom/msm8952-generalmobile-shamrock.dts    |  89 +++++++
 arch/arm64/boot/dts/qcom/msm8952.dtsi              | 208 ++++++++++++++++
 drivers/i2c/busses/i2c-qcom-cci.c                  |   3 +
 drivers/media/platform/qcom/camss/camss-csiphy.c   |   1 +
 drivers/media/platform/qcom/camss/camss-ispif.c    |   7 +-
 drivers/media/platform/qcom/camss/camss-vfe-4-1.c  |  43 +++-
 drivers/media/platform/qcom/camss/camss-vfe-vbif.c |  12 +-
 drivers/media/platform/qcom/camss/camss-vfe.c      |   1 +
 drivers/media/platform/qcom/camss/camss-vfe.h      |  12 +
 drivers/media/platform/qcom/camss/camss.c          | 204 ++++++++++++++-
 drivers/media/platform/qcom/camss/camss.h          |   1 +
 13 files changed, 850 insertions(+), 11 deletions(-)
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

