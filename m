From: Alexandre Marquet <tb@a-marquet.fr>
Subject: [PATCH v2 0/4] DRM Google Nexus 10 display support
Date: Sun, 06 Dec 2026 00:44:24 +0100
Message-Id: <20261206-drm-misc-next-manta-auxbus-v2-0-390b739ce0db@a-marquet.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANihFGsC/32NSw6CMBQAr0K69pl+RNSV9zAs+nmVmlC0H4Ih3
 N2CcetyksnMTCIGh5FcqpkEHF10gy/AdxXRnfR3BGcKE075kVEuwIQeehc1eJwS9NInCTJPKkd
 oVK2oNWdJxYmUwDOgddMWv7Vfjlk9UKe1uBqdi2kI7+0+stX7jZp/o5EBBSEPtRba1oKZqyxCe
 GVMextIuyzLBz4XDIXZAAAA
X-Change-ID: 20261023-drm-misc-next-manta-auxbus-7b5b0fd9a038
To: Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jingoo Han <jingoohan1@gmail.com>, Inki Dae <inki.dae@samsung.com>, 
 Inki Dae <daeinki@gmail.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, 
 Douglas Anderson <dianders@chromium.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 Lukas Timmermann <linux@timmermann.space>, 
 Henrik Grimler <henrik@grimler.se>, Hendrik Noack <hendrik-noack@gmx.de>, 
 Nikita Zhandarovich <n.zhandarovich@fintech.ru>, 
 Alexandre Marquet <tb@a-marquet.fr>, 
 Marek Szyprowski <m.szyprowski@samsung.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796514285; l=3280;
 i=tb@a-marquet.fr; s=20261023; h=from:subject:message-id;
 bh=+ke+DSmnAtJkPa5efhciC6JxLVWkxsZilovEyOAN6LQ=;
 b=+/I1efluoiQ+ix7AnMlui1bKPDUDhB7jMAMltXdNl2qT/e4KarzV1l8oHdGItnQV3eO9db2Gl
 WTgY17pPgR9AO5APJlIySJmIR9ooNn8SIUtJHPxjDWnaHa2DsrHgIzg
X-Developer-Key: i=tb@a-marquet.fr; a=ed25519;
 pk=zVRSO6FDK46rqmeA2GuzAhM24eFlUq1QpmXi9/KCFyk=
X-Endpoint-Received: by B4 Relay for tb@a-marquet.fr/20261023 with auth_id=1334
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series proposes to add an entry in panel_edp for the panel used in
the Google Nexus 10, as well as two modifications in analogix_dp and
exynos_dp, which allow to effectively enable the use of DP AUX channel
on the platform.

Signed-off-by: Alexandre Marquet <tb@a-marquet.fr>
---
This is v2 of the series submitted on 2026-10-27 [2], containing only
the DRM patches (analogix_dp, exynos_dp, panel_edp) that were separated
from the original display support series [1].

Changes in v2:
- PATCH 1/4: Release DP_INC_BG if needed, and make sure not to change
  the current behaviour of analogix_dp_set_analog_power_down() when
  called with ANALOG_TOTAL.
- PATCH 2/4: Fix typos in commit message, better description of the
  changes.
- PATCH 3/4 (new): put the various panel_delay in panel_edp in lexical
  order
- PATCH 4/4 (was 3/3 in v1): - Fix typo in the commit message.
			     - Add and use a new panel_delay
			       delay_200_500_e97.
			     - Document the source and reasoning for the
			       display timings in the commit message

Please note that a functionally equivalent (and better described)
version of PATCH 2/4 can be found in [3].

[1] https://lore.kernel.org/all/20260423-manta-display-v1-0-196f80c5673a@timmermann.space/
[2] https://patch.msgid.link/20261027-drm-misc-next-manta-auxbus-v1-0-3a45c3cf531d@a-marquet.fr
[3] https://lore.kernel.org/all/20261119223843.3694307-1-m.szyprowski@samsung.com/

To: Andrzej Hajda <andrzej.hajda@intel.com>
To: Neil Armstrong <neil.armstrong@linaro.org>
To: Robert Foss <rfoss@kernel.org>
To: Laurent Pinchart <Laurent.pinchart@ideasonboard.com>
To: Jonas Karlman <jonas@kwiboo.se>
To: Jernej Skrabec <jernej.skrabec@gmail.com>
To: Luca Ceresoli <luca.ceresoli@bootlin.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Jingoo Han <jingoohan1@gmail.com>
To: Inki Dae <inki.dae@samsung.com>
To: Seung-Woo Kim <sw0312.kim@samsung.com>
To: Kyungmin Park <kyungmin.park@samsung.com>
To: Krzysztof Kozlowski <krzk@kernel.org>
To: Peter Griffin <peter.griffin@linaro.org>
To: Alim Akhtar <alim.akhtar@samsung.com>
To: Douglas Anderson <dianders@chromium.org>
To: Jessica Zhang <jesszhan0024@gmail.com>
Cc: dri-devel@lists.freedesktop.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-samsung-soc@vger.kernel.org

---
Alexandre Marquet (4):
      drm/bridge: analogix_dp: deassert DP_PHY_PD on power-on for exynos
      drm/exynos: exynos_dp: change poweron/off to encoder enable/disable
      drm/panel-edp: put panel delays in lexical order
      drm/panel-edp: Add SEC LTL101DL02-002 panel

 drivers/gpu/drm/bridge/analogix/analogix_dp_reg.c |  84 +++++++------
 drivers/gpu/drm/exynos/exynos_dp.c                |  40 ++-----
 drivers/gpu/drm/panel/panel-edp.c                 | 138 ++++++++++++----------
 3 files changed, 132 insertions(+), 130 deletions(-)
---
base-commit: b5a1ab58fb6535064d79c26f3d53936e88769339
change-id: 20261023-drm-misc-next-manta-auxbus-7b5b0fd9a038

Best regards,
--  
Alexandre Marquet <tb@a-marquet.fr>

