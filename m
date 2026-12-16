From: Maksym Holovach <nergzd@nergzd723.xyz>
Subject: [PATCH 0/6] arm64: dts: qcom: Add OnePlus Pad 4
Date: Wed, 16 Dec 2026 12:27:02 +0200
Message-Id: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWRtIRhqoVxEXafLXjmgsmbYUS
 u9u1OW3eG8nRREoXZqdClZReecKd2oojiHfYSRVE1v2jh0biXiGnMwy6VwQXiZwh9Z7m2w8U82
 mgkG23/J6+1uX/oE4fz90HB/2pt2XdAAAAA==
X-Change-ID: 20261212-iceland-upstream-a29e5660d0c3
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Pengyu Luo <mitltlatltl@gmail.com>
Cc: Markuss Broks <markuss.broks@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Maksym Holovach <nergzd@nergzd723.xyz>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797416846; l=2600;
 i=nergzd@nergzd723.xyz; s=20261216; h=from:subject:message-id;
 bh=2lDAGBB2kARO+QAxRkqOFtkyKeAp9IyEqHeNyITTu5A=;
 b=frgIznTQKNFE0UJiQU1PhMLIw2SQv6WE4bY8d59jZ3e2evi6a6it5oiEorQvBVMeXgizgR/fO
 hOiv/Iv/bhyBiIxmPIvngziv1VuI89Y0dpkABS/Ip1mCpfpDeY5ae4E
X-Developer-Key: i=nergzd@nergzd723.xyz; a=ed25519;
 pk=l4Kv6d/WWY9ktcvzgtfrNUijHOXbS+pA96S64LWOISc=
X-Endpoint-Received: by B4 Relay for nergzd@nergzd723.xyz/20261216 with auth_id=1896
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds initial support for the OnePlus Pad 4 (iceland), a
tablet based on Kaanapali platform (SM8850), with initial support of drivers
that are already upstream: UFS, USB-C in host and device mode with
orientation through pmic_glink and the WCD9395 SBU switch, the 3392x2400
dual-link DSI panel, the GPU, the ADSP and CDSP, the volume keys and the
hall sensor of a cover as lid switch.

Patch 1 documents the board. Patches 2 to 4 add the panel, a CSOT XN251
on a Novatek NT36536, to the existing NT36536 driver; its init sequence
has to send the DSC PPS before sleep out, which patch 3 allows. Patch 5
adds the second DSI controller and PHY of Kaanapali and patch 6 the
board.

Devices which have no drivers are described in the bus nodes: the two
KTZ8869 backlight drivers, which also supply the panel's 5.5 V bias,
Wi-Fi and Bluetooth (WCN7860), audio, the touchscreen and pen, and the
cameras.

Tested on a OnePlus Pad 4 with next-20261211. It boots from UFS to the
login screen, the panel works, including blanking and unblanking,
USB-C works in device mode in both cable orientations with the WCD9395
switch, the ADSP and CDSP start, the GPU firmware loads, the volume keys
work, and suspend and resume work.

This work is inspired by map220v's sm8850-mainline tree [1], which first
brought up mainline Linux on this tablet (and its Chinese variants, the
OnePlus Pad 3 Pro and OPPO Pad 5 Pro), including its device tree, the
panel and the second DSI controller. Thanks to map220v for that work.

[1] https://github.com/map220v/sm8850-mainline

---
Maksym Holovach (6):
      dt-bindings: arm: qcom: Add OnePlus Pad 4
      dt-bindings: display: panel: novatek,nt36536: Add CSOT XN251
      drm/panel: novatek-nt36536: Send the PPS from the init sequence
      drm/panel: novatek-nt36536: Add CSOT XN251
      arm64: dts: qcom: kaanapali: Add the second DSI controller and PHY
      arm64: dts: qcom: Add OnePlus Pad 4

 Documentation/devicetree/bindings/arm/qcom.yaml    |    1 +
 .../bindings/display/panel/novatek,nt36536.yaml    |    3 +-
 arch/arm64/boot/dts/qcom/Makefile                  |    1 +
 .../boot/dts/qcom/kaanapali-oneplus-iceland.dts    | 1054 ++++++++++++++++++++
 arch/arm64/boot/dts/qcom/kaanapali.dtsi            |   90 +-
 drivers/gpu/drm/panel/panel-novatek-nt36536.c      |  262 ++++-
 6 files changed, 1402 insertions(+), 9 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261212-iceland-upstream-a29e5660d0c3

Best regards,
--  
Maksym Holovach <nergzd@nergzd723.xyz>

