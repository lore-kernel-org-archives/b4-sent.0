From: Vladlen Grachev <webholt@gmail.com>
Subject: [PATCH 0/4] Add the display panel of the OnePlus 3 and 3T
Date: Wed, 30 Dec 2026 19:50:16 +0000
Message-Id: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI2MD3fwC4xLdgsS81Bxdo+SU1CRzixTL1ERjJaCGgqLUtMwKsGHRsbW
 1ABz3EaRcAAAA
X-Change-ID: 20261230-op3t-panel-2cdeb78d9ea3
To: Vladlen Grachev <webholt@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Yassine Oudjana <y.oudjana@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798660278; l=2179;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=tUyiaMMBeUz6S7i+uM6ZH5QfFri3BkMDNEtHe12QNXk=;
 b=gXAey3Z+HDrH1isuAMdQNl7r8lDC6TOnMJNOSwYlFnMnRg9eAOV+PxWxGKRLtLNXSkmNOHOwh
 4B3TGbTTawED0FU+8b+PXxRvBPLY/79EtGQ6JOSzFm9NpNzHDZoKrFQ
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OnePlus 3 uses a panel with the Samsung S6E3FA3 controller. The 3T
was made with either that panel or one with the Samsung S6E3FA5. The
two panels differ only in the init sequence, so one driver handles both
and picks the sequence by the compatible. I can split it into two
drivers if you prefer, but I don't see much benefit in that. The
OnePlus 5 also uses the S6E3FA5, with the same init sequence in its
vendor device tree, but I did not test it there.

The model names of the panels are not known, so the compatibles name
the controllers.

The last patch renames msm8996-oneplus3t.dts to a dtsi and only moves
the panel compatible out of it, so the other patches for this file that
are on the list now still apply with git am -3.

Testing:
- S6E3FA5: tested on a OnePlus 3T (display, brightness, blanking and
  unblanking).
- S6E3FA3: not tested yet. An older driver for this panel in the
  msm8996 mainline fork was used on OnePlus 3 phones.

---
Vladlen Grachev (4):
      dt-bindings: display: panel: Add Samsung S6E3FA3 and S6E3FA5
      drm/panel: Add Samsung S6E3FA3/S6E3FA5 panel driver
      arm64: dts: qcom: msm8996-oneplus: Add the display panel
      arm64: dts: qcom: msm8996-oneplus3t: Add the S6E3FA3 panel variant

 .../bindings/display/panel/samsung,s6e3fa5.yaml    |  72 +++++
 MAINTAINERS                                        |   6 +
 arch/arm64/boot/dts/qcom/Makefile                  |   3 +-
 .../boot/dts/qcom/msm8996-oneplus-common.dtsi      |  23 ++
 arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts      |   4 +
 .../boot/dts/qcom/msm8996-oneplus3t-s6e3fa3.dts    |  14 +
 .../boot/dts/qcom/msm8996-oneplus3t-s6e3fa5.dts    |  14 +
 ...sm8996-oneplus3t.dts => msm8996-oneplus3t.dtsi} |   0
 drivers/gpu/drm/panel/Kconfig                      |  11 +
 drivers/gpu/drm/panel/Makefile                     |   1 +
 drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c      | 325 +++++++++++++++++++++
 11 files changed, 472 insertions(+), 1 deletion(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261230-op3t-panel-2cdeb78d9ea3

Best regards,
-- 
Vladlen Grachev <webholt@gmail.com>

