From: Birk Skyum <birk.skyum@pm.me>
Subject: [PATCH 0/2] arm64: dts: qcom: Add the ASUS ProArt PZ14 (HT7407NA)
Date: Tue, 01 Dec 2026 12:36:43 +0100
Message-Id: <20261201-qcom-asus-proart-pz14-v1-0-84d98e88d8d2@pm.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm3CDCDRqxgWdSxSE5mxBWMk3
 J1Rlm/x/wLGKmxwLhZQfotJHDPcoYAw0HhnlFs2+NIfnS8dvkJ8ItlsmDSSTpi+rsaTb9qK6ra
 piCG3SbmXz/976XbbfH1wmH4zWNcNx8Jd1XkAAAA=
X-Change-ID: 20261201-qcom-asus-proart-pz14-92573a4753ae
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796125004; l=1193;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=Kfkfhwyr5++en/LKD7u93GK0URzVMetGNNshlKsIce0=;
 b=CcPoeAISIjka7DtsG0fv+fMMN10Tq7uSfLfXU9iLjekjiG9c+Ec2gp9k0tlwkyDC0oz5v3iAv
 4YT8VLuOurTDjecMOo2n1Gg50EOsHPm1aJNCX1wq2ZEb0dUD1vNYj9V
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the device tree binding and device tree for the ASUS
ProArt PZ14 (HT7407NA), a 14-inch OLED tablet with a detachable USB
keyboard cover built on the Snapdragon X2 Elite (Glymur, X2E-88-100).

Hardware testing confirmed installation and daily operation with the
2880x1800 @ 144 Hz OLED panel, Adreno GPU compositing, USB keyboard
cover, NVMe storage, and Wi-Fi.

Verified with make dt_binding_check DT_SCHEMA_FILES=arm/qcom.yaml,
make W=1, and make CHECK_DTBS=y (zero new warnings beyond the
pre-existing glymur.dtsi fastrpc compute-cb schema notices).

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
Birk Skyum (2):
      dt-bindings: arm: qcom: Add the ASUS ProArt PZ14 (HT7407NA)
      arm64: dts: qcom: Add the ASUS ProArt PZ14 (HT7407NA)

 Documentation/devicetree/bindings/arm/qcom.yaml    |    1 +
 arch/arm64/boot/dts/qcom/Makefile                  |    1 +
 .../dts/qcom/glymur-asus-proart-pz14-ht7407na.dts  | 1017 ++++++++++++++++++++
 3 files changed, 1019 insertions(+)
---
base-commit: ef922b721a5e99348fc1f5801fdeb427ee14ee9f
change-id: 20261201-qcom-asus-proart-pz14-92573a4753ae

Best regards,
--  
Birk Skyum <birk.skyum@pm.me>

