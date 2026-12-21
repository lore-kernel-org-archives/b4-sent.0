From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH v2 0/4] drm/panel: Dedicated driver for the LG
 LH500WX1-SD03
Date: Tue, 22 Dec 2026 00:54:03 +0700
Message-Id: <20261222-lg-lh500wx1-panel-v2-0-6d3c57df97a5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/33Nyw6CMBCF4VdpZs2YdgIirHwPw6LWAcaUS1pED
 OHdDbh3eZI/31khchCOUKoVAs8SZeihVJQocK3tG0Z5QKmANJ0NkUbfoG8zrd+LwdH27LFgTi8
 1O9I2hUTBGLiW5TBv1W/H1/3JbtqhvWglTkP4HKez2bt//mxQI6c2y02RU17ra9NZ8Sc3dFBt2
 /YFdFSmH8QAAAA=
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
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797875643; l=4194;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=TgSN1KU4PEX1GCeQddZzwFkZE1sntfXgZba3f3fmo54=;
 b=rviUbY61WcAK+kaa3nif0NCU3JlLr3IK8wDdbdIFVIQ4T2xKNUjdVx8OB4L+oSVNMefleUrwd
 wYFSSClESSiB4n/y9WCf7GHbysKWV9EH/idzCXck8VzPnsbT053Ifu/
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LG LH500WX1-SD03 of the NVIDIA SHIELD Portable (roth) is currently
handled by panel-simple, which only works while the bootloader setup
lasts: after a reset or power cycle the picture is smeared.

This follows the same approach as the LG LD070WX3-SL01 (88a18859791e,
02349a513683): a dedicated binding with both supplies, a driver with the
downstream init sequence, and the 2.8 V rail handed to the panel instead
of staying always-on.

Note on complementary drm/tegra fix: switching .clock to the 60 Hz
timing expression (66347 kHz) lowers Tegra DSI plld from 402 MHz to
399 MHz. Below 400 MHz, drivers/gpu/drm/tegra/{dsi.c,mipi-phy.c} hits
integer-ns rounding and a T_CLK-PRE bug (8 ns instead of 8 * UI), causing
DSI_TIMING_FIELD() to underflow to 0xff and time out (-110) during init.
A complementary standalone patch ("drm/tegra: dsi: Compute D-PHY timings
in picoseconds and fix T_CLK-PRE") has been submitted separately [1]
to fix this in drm/tegra.

Tested on an NVIDIA SHIELD Portable across boot and DPMS off/on cycles
together with the drm/tegra D-PHY timing fix. Patches 3 and 4 are for the
Tegra tree.

I wrote the driver and DT changes. An AI assistant was used for code
review, to help finalize the simple-framebuffer node, to draft the cover
letter and commit messages, and to run the builds, DT checks, and
on-device tests.

[1] https://patch.msgid.link/20261222-tegra-dsi-dphy-ps-v1-1-8b21cb036ae1@gmail.com

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Changes in v2:
- Driver: drop top comment, <linux/mod_devicetable.h>, bpc = 8,
  mipi_dsi_set_drvdata(), and manual remove() callback.
- Driver: switch to devm_drm_panel_add() and devm_mipi_dsi_attach().
- Driver: request reset GPIO with GPIOD_OUT_LOW in probe() and pulse it
  with gpiod_set_value_cansleep() in prepare().
- Driver: express .clock as (720 + 12 + 4 + 112) * (1280 + 8 + 4 + 12) *
  60 / 1000 (requires the complementary drm/tegra D-PHY timing fix).
- Driver: keep MIPI_DSI_MODE_LPM unset — tested on hardware, enabling LPM
  leaves the panel blank (with backlight on) and triggers -110 on
  SET_DISPLAY_OFF.
- DTS: squash v1 patches 3 and 4 into a single patch.
- DTS: add a simple-framebuffer node and reserved-memory region for
  smooth bootloader-to-DRM handoff.
- Link to v1: https://patch.msgid.link/20261220-lg-lh500wx1-panel-v1-0-e4a5719727f0@gmail.com

To: Neil Armstrong <neil.armstrong@linaro.org>
To: Jessica Zhang <jesszhan0024@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Alexandre Hamamdjian <azkali.limited@gmail.com>
To: Thierry Reding <thierry.reding@gmail.com>
To: Sam Ravnborg <sam@ravnborg.org>
To: Thierry Reding <thierry.reding@kernel.org>
To: Jonathan Hunter <jonathanh@nvidia.com>
Cc: dri-devel@lists.freedesktop.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-tegra@vger.kernel.org

---
Alexandre Hamamdjian (4):
      dt-bindings: display: panel: Document LG LH500WX1-SD03 properly
      drm/panel: Add LG LH500WX1-SD03 panel driver
      ARM: tegra: roth: Add panel reset GPIO and power supplies
      ARM: tegra: roth: Add simple-framebuffer node

 .../bindings/display/panel/lg,lh500wx1-sd03.yaml   |  66 ++++++
 .../bindings/display/panel/panel-simple-dsi.yaml   |   2 -
 arch/arm/boot/dts/nvidia/tegra114-roth.dts         |  42 +++-
 drivers/gpu/drm/panel/Kconfig                      |  12 ++
 drivers/gpu/drm/panel/Makefile                     |   1 +
 drivers/gpu/drm/panel/panel-lg-lh500wx1-sd03.c     | 223 +++++++++++++++++++++
 drivers/gpu/drm/panel/panel-simple.c               |  31 ---
 7 files changed, 340 insertions(+), 37 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261220-lg-lh500wx1-panel-9ee48fec20a4

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

