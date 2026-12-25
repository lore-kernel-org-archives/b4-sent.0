From: Nizat Mikayilli <nacht@dxdmail.cc>
Subject: [PATCH 0/3] arm64: dts: qcom: sm8550-samsung-gts9wifi: Fix
 microphones
Date: Fri, 25 Dec 2026 11:28:15 +0100
Message-Id: <20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBPSUqqrRIuw0WaRhhMVSHdPW
 r7F/xkYEyHDWGVIeBFTDAWyrsBuS/AoaC0G1SgjldLCnzzc5EjsZFM8thiQhbG6dX0nuxUNlPR
 I6Oj5t9P8vh9eNTPmZgAAAA==
X-Change-ID: 20261225-gts9wifi-microphones-6c53f8414de6
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798194504; l=1013;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=cK5gxoKXFvgMps0RI/cTj8FV08zKEH1HMejEZuCsZnE=;
 b=UMBGVo82tHC2IRglG6nTsC/Ip7qZe4mJFt9Er0q4ApZX6Pssiacl4NgxP/5D6svvDyTH/83JN
 XJP2YjAdmklA8BYe7dc3IzM6zFcmpd4MuxzX68QNQwuMsKCvPkUTSuw
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix the microphone setup of the Samsung Galaxy Tab S9 Wi-Fi, and build
the driver of its speaker amplifiers.

Tested on the tablet, playback and recording work.

The display series changes the lines next to patch 1, so git am needs -3
if that goes in first:
https://lore.kernel.org/r/20261224-gts9wifi-enable-display-v1-0-59c9ce2acecd@dxdmail.cc

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
Nizat Mikayilli (3):
      arm64: dts: qcom: sm8550-samsung-gts9wifi: Fix DMIC clock and pins
      arm64: dts: qcom: sm8550-samsung-gts9wifi: Switch DMIC supply on demand
      arm64: defconfig: Enable CS35L45 amplifier driver

 .../boot/dts/qcom/sm8550-samsung-gts9wifi.dts      | 40 ++++++++++------------
 arch/arm64/configs/defconfig                       |  1 +
 2 files changed, 19 insertions(+), 22 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261225-gts9wifi-microphones-6c53f8414de6

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

