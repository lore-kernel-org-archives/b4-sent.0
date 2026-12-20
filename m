From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/4] drm/panel: Dedicated driver for the LG LH500WX1-SD03
Date: Sun, 20 Dec 2026 11:55:12 +0700
Message-Id: <20261220-lg-lh500wx1-panel-v1-0-e4a5719727f0@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMTQrCMBAG0KuEWXdgMlTRXEVcxPi1HQmxJP4US
 u8u6vJt3koN1dAouJUqXtbsXig43zlKUywj2K4UHKno3qsK55HztBN5L57nWJD5CPSHAUkl9tQ
 5misGW37n6fx3e15uSI9vRNv2AWUCIq51AAAA
X-Change-ID: 20261220-lg-lh500wx1-panel-9ee48fec20a4
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Thierry Reding <thierry.reding@gmail.com>, Sam Ravnborg <sam@ravnborg.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797742513; l=1526;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=a7DcSDfrXNFB7AlD6o88EqCfBE1fvC5QlquhbXir4VA=;
 b=xRs3gKoeU48usSExXH/F14weMCFOuaGu7cQQDZOsi1FKYAVZ+s5ZrUeOr7oosqMbEpWoMCMey
 gFkOuvyeNa3CyIaPprNGTZZiSwLbmwFSd/Hrw4Z4bqoqSHCSHiWZqKn
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LG LH500WX1-SD03 of the NVIDIA SHIELD Portable (roth) is handled by
panel-simple, which only works while the bootloader setup lasts: after
a reset or a power cycle the picture is smeared.

Same approach as for the LG LD070WX3-SL01 (88a18859791e, 02349a513683):
own binding with both supplies, a driver with the downstream init
sequence, and the 2.8 V rail handed to the panel instead of always-on.

Tested on a SHIELD Portable over panel off/on cycles. Patches 3 and 4
are for the Tegra tree.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Alexandre Hamamdjian (4):
      dt-bindings: display: panel: Document LG LH500WX1-SD03 properly
      drm/panel: Add LG LH500WX1-SD03 panel driver
      ARM: tegra: roth: Add the panel reset GPIO
      ARM: tegra: roth: Hook up both panel supplies

 .../bindings/display/panel/lg,lh500wx1-sd03.yaml   |  66 ++++++
 .../bindings/display/panel/panel-simple-dsi.yaml   |   2 -
 arch/arm/boot/dts/nvidia/tegra114-roth.dts         |   9 +-
 drivers/gpu/drm/panel/Kconfig                      |  12 +
 drivers/gpu/drm/panel/Makefile                     |   1 +
 drivers/gpu/drm/panel/panel-lg-lh500wx1-sd03.c     | 241 +++++++++++++++++++++
 drivers/gpu/drm/panel/panel-simple.c               |  31 ---
 7 files changed, 325 insertions(+), 37 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-lg-lh500wx1-panel-9ee48fec20a4

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

