From: Nizat Mikayilli <nacht@dxdmail.cc>
Subject: [PATCH 0/2] arm64: dts: qcom: sm8550-samsung-gts9wifi: Enable
 display
Date: Thu, 24 Dec 2026 22:24:10 +0100
Message-Id: <20261224-gts9wifi-enable-display-v1-0-59c9ce2acecd@dxdmail.cc>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3M3QpAQBBA4VfRXJtibMSryMVagykt7chP8u42l
 9/FOQ8oB2GFJnkg8CEqq4/I0wTcbP3EKEM0UEZlTmRw2rU+ZRRkb/uFcRDdFntjkZnKUVWbgh3
 Eegs8yvWf2+59P12NsYtpAAAA
X-Change-ID: 20261224-gts9wifi-enable-display-3047c27943ec
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798147453; l=906;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=YxmES0vL9wkcprDtgbllJ1jv4m3tS9k5ibdOn6Lyq1U=;
 b=X2QzH7ToYyO/EcBqbY0xlA0/TWuUuMC6fRlf0DRjmX73+hJsLqqTjM9DA/BTuuWSv7lyoEp0h
 zC+Gi5SdUxSB60VGtetGwL25z8M+A0ybayfWw46jTe5metXGvT9ZbEo
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This enables the display of the Samsung Galaxy Tab S9 Wi-Fi. Patch 1 is
for drm-misc and patch 2 for the qcom tree. Without patch 1, dtbs_check
warns about the missing vddio-supply in patch 2. The panel binding and
driver are already in Linus' tree.

Tested on the tablet, including suspend and resume.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
Nizat Mikayilli (2):
      dt-bindings: display: panel: anapass,ana38407: Make vddio-supply optional
      arm64: dts: qcom: sm8550-samsung-gts9wifi: Enable display

 .../bindings/display/panel/anapass,ana38407.yaml   |  2 -
 .../boot/dts/qcom/sm8550-samsung-gts9wifi.dts      | 68 ++++++++++++++++++++--
 2 files changed, 63 insertions(+), 7 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-gts9wifi-enable-display-3047c27943ec

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

