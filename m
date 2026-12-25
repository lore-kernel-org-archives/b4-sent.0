From: Nizat Mikayilli <nacht@dxdmail.cc>
Subject: [PATCH v2 0/4] arm64: dts: qcom: sm8550-samsung-gts9wifi: Enable
 display
Date: Fri, 25 Dec 2026 13:26:41 +0100
Message-Id: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CQAxFr0K6tgYKSsYV9zAsxk6BJghkhiCEc
 HdHLuDyveS/v0MQrxLgkezgZdGg4xCBLglwZ4dWUF1koJTuGVGB7RzMRxtFGeyrF3Qapt5umKd
 FyVSaIheGuJ68NLqe5WcdudMwj347j5bsZ/83lwxTvBk2LGRZ2FVudW+r/ZUZ6uM4vlDBxC2/A
 AAA
X-Change-ID: 20261224-gts9wifi-enable-display-3047c27943ec
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798201602; l=1737;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=5UkHyANnH9u4FyRLHjMIuW+oULHLFXO/pk32i6grwUU=;
 b=YFAHNgnxhWV1Tn24zHdLSxJi7HPK1su5Ks9qr65NAZRByMc8+pVUCNh7E3on4q9qcdh1SGsk1
 HZSpmiXitPrBySmvYIK6jNC7tZbKFs9qj7u0nSTGajRnxQHY/mYr+T/
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This enables the display of the Samsung Galaxy Tab S9 Wi-Fi. The panel
binding and driver are new in 7.5, so patches 1 and 2 are fixes for
drm-misc. Patches 3 and 4 are for the qcom tree. Without patch 1,
dtbs_check warns about the missing vddio-supply in patch 3.

The microphone series changes the lines next to patch 3. If that goes in
first, there is a small conflict and only the dispcc node has to go:
https://lore.kernel.org/r/20261225-gts9wifi-microphones-v1-0-eb9857ca21d5@dxdmail.cc

The driver and device tree changes are tested on the tablet, including
suspend and resume.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
Changes in v2:
- Drop vddio-supply instead of making it optional (Sashiko)
- New patch 2: stop requesting vddio in the panel driver
- New patch 4: enable the panel driver in the arm64 defconfig
- Link to v1: https://lore.kernel.org/r/20261224-gts9wifi-enable-display-v1-0-59c9ce2acecd@dxdmail.cc

---
Nizat Mikayilli (4):
      dt-bindings: display: panel: anapass,ana38407: Drop vddio-supply
      drm/panel: anapass-ana38407: Drop vddio supply
      arm64: dts: qcom: sm8550-samsung-gts9wifi: Enable display
      arm64: defconfig: Enable Anapass ANA38407 panel driver

 .../bindings/display/panel/anapass,ana38407.yaml   |  5 --
 .../boot/dts/qcom/sm8550-samsung-gts9wifi.dts      | 68 ++++++++++++++++++++--
 arch/arm64/configs/defconfig                       |  1 +
 drivers/gpu/drm/panel/panel-anapass-ana38407.c     | 25 ++++----
 4 files changed, 75 insertions(+), 24 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-gts9wifi-enable-display-3047c27943ec

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

