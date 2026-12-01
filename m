From: Birk Skyum <birk.skyum@pm.me>
Subject: [PATCH 0/3] arm64: dts: qcom: Add the Acer Aspire 14 AI and 16 AI
Date: Tue, 01 Dec 2026 12:36:40 +0100
Message-Id: <20261201-qcom-acer-aspire-ai-v1-0-384ff2fe30fe@pm.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxG4auQrm3CdBQSr2JcjMMvlETAVo0J4
 e6OuvwW763kMIXTsVrJ8FLXeSoIu4rykKYerF0xSS1NkDrwPc83ThnGyRc1cFKO7T5Kh9jKQai
 Ui+Gq79/1dP7bn5cR+fFd0bZ9AEIYhUZ3AAAA
X-Change-ID: 20261201-qcom-acer-aspire-ai-37432de37252
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796125000; l=1429;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=fUnpStjDWDNgu3wYkYeDZA5DK24TJ2C4Ipj9tuWcMMQ=;
 b=wZ4uDnYI28jRJsFXlvAPHUoIUlbERAsbgR8DXuasg2d+V/4J0d4fIFYSmTDc/M3lxkiDA7X5l
 7Qb50m2rCqiBuUvnehswtMP4/58s52iCufKBqpbH4Eb36AG8nG73k3Y
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds device tree bindings, QSEECOM allowlist entries, and
device trees (including -el2 overlays) for the Acer Aspire 14 AI
(A14-11M) and Aspire 16 AI (A16-11M), built on the Snapdragon X
(Purwa) platform.

Hardware testing confirmed boot, eDP display, keyboard, Wi-Fi, audio,
and Iris H.264/HEVC video decoding on owner machines.

Verified with make dt_binding_check DT_SCHEMA_FILES=arm/qcom.yaml,
make W=1 on drivers/firmware/qcom/qcom_scm.o and all four DTBs/overlays,
and make CHECK_DTBS=y (zero warnings on both board DTBs).

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
Birk Skyum (3):
      dt-bindings: arm: qcom: Add the Acer Aspire 14 AI and 16 AI
      firmware: qcom: scm: Allow QSEECOM on the Acer Aspire 14 AI and 16 AI
      arm64: dts: qcom: Add the Acer Aspire 14 AI and 16 AI

 Documentation/devicetree/bindings/arm/qcom.yaml    |    2 +
 arch/arm64/boot/dts/qcom/Makefile                  |    4 +
 .../boot/dts/qcom/x1p42100-acer-aspire-14-ai.dts   |   31 +
 .../boot/dts/qcom/x1p42100-acer-aspire-16-ai.dts   |  273 ++++
 .../boot/dts/qcom/x1p42100-acer-aspire-ai.dtsi     | 1621 ++++++++++++++++++++
 drivers/firmware/qcom/qcom_scm.c                   |    2 +
 6 files changed, 1933 insertions(+)
---
base-commit: ef922b721a5e99348fc1f5801fdeb427ee14ee9f
change-id: 20261201-qcom-acer-aspire-ai-37432de37252

Best regards,
--  
Birk Skyum <birk.skyum@pm.me>

