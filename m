From: Birk Skyum <birk.skyum@pm.me>
Subject: [PATCH 0/4] arm64: dts: qcom: Audio fixes for Snapdragon X laptops
Date: Tue, 01 Dec 2026 12:36:36 +0100
Message-Id: <20261201-qcom-x1-laptop-audio-v1-0-d0b2b8b3a38d@pm.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1wgsbSqxQXMZnqFDVpokUQ7
 960Lt/i/wMSR+EE9+KAyB9J4pcMKguwo1kGRnHZoCqlSVWEb+tn3AknE1Yf0GxOPJK7NaZuda8
 bCzkNkZ+y/7eP7nLa+hfb9feC8/wCkauLHHgAAAA=
X-Change-ID: 20261201-qcom-x1-laptop-audio-1d85a476b65c
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796124997; l=1400;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=15uxMxyISKwxoSztCzkLnuoRBcPR0ZWXO1ky+lgZy04=;
 b=6eiRsY9yAumfpMpCdTyKWEfauaouyU52bdpP6cPEs3JcSvt3DKhVM5P4azyhOpmcyeB46qGuR
 jzmWRNpiUZFBVEMK5MHdPiIut1l8ZGFOYH/aWt3vVnRxmIjic5ij1ai
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two audio issues across already-upstream Snapdragon X
laptops:

1. Route HP OmniBook X 14 internal microphones (VA DMIC0/1) to MIC BIAS1
   instead of MIC BIAS3 so they are powered during capture.
2. Add DisplayPort audio playback DAI links on the HP OmniBook X 14,
   ASUS Zenbook A14, and Microsoft Surface Laptop 7 (Romulus), matching
   their upstream topologies in linux-firmware.

All six affected DTBs (x1e80100/x1p42100 OmniBook X 14, Zenbook A14,
and Romulus 13/15) build cleanly with W=1 and pass dtbs_check with zero
warnings.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
Birk Skyum (4):
      arm64: dts: qcom: x1-hp-omnibook-x14: Power the DMICs from MIC BIAS1
      arm64: dts: qcom: x1-hp-omnibook-x14: Add the DisplayPort audio links
      arm64: dts: qcom: x1-asus-zenbook-a14: Add the DisplayPort audio links
      arm64: dts: qcom: x1e80100-romulus: Add the DisplayPort audio links

 arch/arm64/boot/dts/qcom/x1-asus-zenbook-a14.dtsi  | 48 ++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/x1-hp-omnibook-x14.dtsi   | 40 ++++++++++++++++--
 .../boot/dts/qcom/x1e80100-microsoft-romulus.dtsi  | 32 +++++++++++++++
 3 files changed, 116 insertions(+), 4 deletions(-)
---
base-commit: ef922b721a5e99348fc1f5801fdeb427ee14ee9f
change-id: 20261201-qcom-x1-laptop-audio-1d85a476b65c

Best regards,
--  
Birk Skyum <birk.skyum@pm.me>

