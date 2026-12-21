From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Tue, 22 Dec 2026 00:53:31 +0700
Subject: [PATCH] drm/tegra: dsi: Compute D-PHY timings in picoseconds and
 fix T_CLK-PRE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-tegra-dsi-dphy-ps-v1-1-8b21cb036ae1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMwQrCMAwA0F8JOS/QxuGgvyIeahO3eJilmUMZ+
 3dxHt/lbejaTB0TbNh0NbfnjAliB1imPI9KJpgAOfA5MjMtOrZM4kZSpw9Vp9MQ+kFylCIBO8D
 a9G7v47xc//bX7aFl+UW4718a5r97dQAAAA==
X-Change-ID: 20261222-tegra-dsi-dphy-ps-37047da1dcd0
To: Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Thierry Reding <treding@nvidia.com>, 
 Svyatoslav Ryhel <clamor95@gmail.com>, dri-devel@lists.freedesktop.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797875610; l=8954;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=WfPuUmigVRXaQtqMaLNec1/OFP/uY9ROR//H2JR42Rw=;
 b=sWrj4XlETWNIvPw/kudTrsJCZU9vN4SUL4te8J7+XDD+kc4AYOxhFoYVkccrXjqOlOm5ESLop
 vd39a6FFdmGDtZAkmRX5svJENDCAcNN7c5TiZ4xNjMccISD1+l+4pjo
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tegra_dsi_encoder_atomic_check() computes state->period in integer
nanoseconds via DIV_ROUND_CLOSEST(NSEC_PER_SEC, plld), which introduces
a 50% quantization jump from 2 ns to 3 ns at plld = 400 MHz. In
addition, mipi_dphy_timing_get_default() hardcodes timing->clkpre to 8
(ns) instead of 8 * period (8 UI per MIPI D-PHY spec v1.2, Section 6.9,
Table 14).

Whenever the byte clock period exceeds 16 ns (plld < 400 MHz),
DSI_TIMING_FIELD(timing->clkpre, byte_period, 1) evaluates
DIV_ROUND_CLOSEST(8, byte_period) - 1 = 0 - 1, wrapping & 0xff to 0xff
(255 byte clocks) in DSI_PHY_TIMING_2 and causing DSI command transfers
to time out (-ETIMEDOUT).

Convert state->period (using DIV_ROUND_CLOSEST_ULL(1000000000000ULL,
plld)) and the Tegra-private mipi-phy timing table/validator to
picoseconds, and express clkpre as 8 * period.

This is a complementary fix for the LG LH500WX1-SD03 panel driver series
(v2), whose 60 Hz mode (66347 kHz, plld = 399 MHz) triggers the bug.
Tested on an NVIDIA SHIELD Portable (tegra114-roth) across boot and
DPMS off/on cycles.

Fixes: dec727399a4b ("drm/tegra: Add DSI support")
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
I wrote the timing conversion and T_CLK-PRE changes. An AI assistant
helped diagnose the integer-ns rounding and T_CLK-PRE underflow, drafted
this commit message, and ran the builds and on-device tests.
---
 drivers/gpu/drm/tegra/dsi.c      | 19 ++++++-----
 drivers/gpu/drm/tegra/mipi-phy.c | 72 ++++++++++++++++++++--------------------
 drivers/gpu/drm/tegra/mipi-phy.h |  2 +-
 3 files changed, 47 insertions(+), 46 deletions(-)

diff --git a/drivers/gpu/drm/tegra/dsi.c b/drivers/gpu/drm/tegra/dsi.c
index b5806a53e75a..fd37ef3bb80d 100644
--- a/drivers/gpu/drm/tegra/dsi.c
+++ b/drivers/gpu/drm/tegra/dsi.c
@@ -785,18 +785,19 @@ static void tegra_dsi_soft_reset(struct tegra_dsi *dsi)
 		tegra_dsi_soft_reset(dsi->slave);
 }
 
-static struct drm_connector_state *
-tegra_dsi_connector_create_state(struct drm_connector *connector)
+static void tegra_dsi_connector_reset(struct drm_connector *connector)
 {
-	struct tegra_dsi_state *state;
+	struct tegra_dsi_state *state = kzalloc_obj(*state);
 
-	state = kzalloc_obj(*state);
 	if (!state)
-		return ERR_PTR(-ENOMEM);
+		return;
 
-	__drm_atomic_helper_connector_state_init(&state->base, connector);
+	if (connector->state) {
+		__drm_atomic_helper_connector_destroy_state(connector->state);
+		kfree(connector->state);
+	}
 
-	return &state->base;
+	__drm_atomic_helper_connector_reset(connector, &state->base);
 }
 
 static struct drm_connector_state *
@@ -816,10 +817,10 @@ tegra_dsi_connector_duplicate_state(struct drm_connector *connector)
 }
 
 static const struct drm_connector_funcs tegra_dsi_connector_funcs = {
+	.reset = tegra_dsi_connector_reset,
 	.detect = tegra_output_connector_detect,
 	.fill_modes = drm_helper_probe_single_connector_modes,
 	.destroy = tegra_output_connector_destroy,
-	.atomic_create_state = tegra_dsi_connector_create_state,
 	.atomic_duplicate_state = tegra_dsi_connector_duplicate_state,
 	.atomic_destroy_state = drm_atomic_helper_connector_destroy_state,
 	.late_register = tegra_dsi_late_register,
@@ -1013,7 +1014,7 @@ tegra_dsi_encoder_atomic_check(struct drm_encoder *encoder,
 	 * Compute bit clock and round up to the next MHz.
 	 */
 	plld = DIV_ROUND_UP(state->bclk * 8, USEC_PER_SEC) * USEC_PER_SEC;
-	state->period = DIV_ROUND_CLOSEST(NSEC_PER_SEC, plld);
+	state->period = DIV_ROUND_CLOSEST_ULL(1000000000000ULL, plld);
 
 	err = mipi_dphy_timing_get_default(&state->timing, state->period);
 	if (err < 0)
diff --git a/drivers/gpu/drm/tegra/mipi-phy.c b/drivers/gpu/drm/tegra/mipi-phy.c
index 4fe05f2df637..60f0c34e2265 100644
--- a/drivers/gpu/drm/tegra/mipi-phy.c
+++ b/drivers/gpu/drm/tegra/mipi-phy.c
@@ -17,20 +17,20 @@ int mipi_dphy_timing_get_default(struct mipi_dphy_timing *timing,
 				 unsigned long period)
 {
 	timing->clkmiss = 0;
-	timing->clkpost = 70 + 52 * period;
-	timing->clkpre = 8;
-	timing->clkprepare = 65;
-	timing->clksettle = 95;
+	timing->clkpost = 70000 + 52 * period;
+	timing->clkpre = 8 * period;
+	timing->clkprepare = 65000;
+	timing->clksettle = 95000;
 	timing->clktermen = 0;
-	timing->clktrail = 80;
-	timing->clkzero = 260;
+	timing->clktrail = 80000;
+	timing->clkzero = 260000;
 	timing->dtermen = 0;
 	timing->eot = 0;
-	timing->hsexit = 120;
-	timing->hsprepare = 65 + 5 * period;
-	timing->hszero = 145 + 5 * period;
-	timing->hssettle = 85 + 6 * period;
-	timing->hsskip = 40;
+	timing->hsexit = 120000;
+	timing->hsprepare = 65000 + 5 * period;
+	timing->hszero = 145000 + 5 * period;
+	timing->hssettle = 85000 + 6 * period;
+	timing->hsskip = 40000;
 
 	/*
 	 * The MIPI D-PHY specification (Section 6.9, v1.2, Table 14, Page 40)
@@ -43,14 +43,14 @@ int mipi_dphy_timing_get_default(struct mipi_dphy_timing *timing,
 	 * not parameterize on anything other that period, so this code will
 	 * assumes that reverse-direction HS mode is supported and uses n = 4.
 	 */
-	timing->hstrail = max(4 * 8 * period, 60 + 4 * 4 * period);
+	timing->hstrail = max(4 * 8 * period, 60000 + 4 * 4 * period);
 
-	timing->init = 100000;
-	timing->lpx = 60;
+	timing->init = 100000000;
+	timing->lpx = 60000;
 	timing->taget = 5 * timing->lpx;
 	timing->tago = 4 * timing->lpx;
 	timing->tasure = 2 * timing->lpx;
-	timing->wakeup = 1000000;
+	timing->wakeup = 1000000000;
 
 	return 0;
 }
@@ -62,60 +62,60 @@ int mipi_dphy_timing_get_default(struct mipi_dphy_timing *timing,
 int mipi_dphy_timing_validate(struct mipi_dphy_timing *timing,
 			      unsigned long period)
 {
-	if (timing->clkmiss > 60)
+	if (timing->clkmiss > 60000)
 		return -EINVAL;
 
-	if (timing->clkpost < (60 + 52 * period))
+	if (timing->clkpost < (60000 + 52 * period))
 		return -EINVAL;
 
-	if (timing->clkpre < 8)
+	if (timing->clkpre < 8 * period)
 		return -EINVAL;
 
-	if (timing->clkprepare < 38 || timing->clkprepare > 95)
+	if (timing->clkprepare < 38000 || timing->clkprepare > 95000)
 		return -EINVAL;
 
-	if (timing->clksettle < 95 || timing->clksettle > 300)
+	if (timing->clksettle < 95000 || timing->clksettle > 300000)
 		return -EINVAL;
 
-	if (timing->clktermen > 38)
+	if (timing->clktermen > 38000)
 		return -EINVAL;
 
-	if (timing->clktrail < 60)
+	if (timing->clktrail < 60000)
 		return -EINVAL;
 
-	if (timing->clkprepare + timing->clkzero < 300)
+	if (timing->clkprepare + timing->clkzero < 300000)
 		return -EINVAL;
 
-	if (timing->dtermen > 35 + 4 * period)
+	if (timing->dtermen > 35000 + 4 * period)
 		return -EINVAL;
 
-	if (timing->eot > 105 + 12 * period)
+	if (timing->eot > 105000 + 12 * period)
 		return -EINVAL;
 
-	if (timing->hsexit < 100)
+	if (timing->hsexit < 100000)
 		return -EINVAL;
 
-	if (timing->hsprepare < 40 + 4 * period ||
-	    timing->hsprepare > 85 + 6 * period)
+	if (timing->hsprepare < 40000 + 4 * period ||
+	    timing->hsprepare > 85000 + 6 * period)
 		return -EINVAL;
 
-	if (timing->hsprepare + timing->hszero < 145 + 10 * period)
+	if (timing->hsprepare + timing->hszero < 145000 + 10 * period)
 		return -EINVAL;
 
-	if ((timing->hssettle < 85 + 6 * period) ||
-	    (timing->hssettle > 145 + 10 * period))
+	if ((timing->hssettle < 85000 + 6 * period) ||
+	    (timing->hssettle > 145000 + 10 * period))
 		return -EINVAL;
 
-	if (timing->hsskip < 40 || timing->hsskip > 55 + 4 * period)
+	if (timing->hsskip < 40000 || timing->hsskip > 55000 + 4 * period)
 		return -EINVAL;
 
-	if (timing->hstrail < max(8 * period, 60 + 4 * period))
+	if (timing->hstrail < max(8 * period, 60000 + 4 * period))
 		return -EINVAL;
 
-	if (timing->init < 100000)
+	if (timing->init < 100000000)
 		return -EINVAL;
 
-	if (timing->lpx < 50)
+	if (timing->lpx < 50000)
 		return -EINVAL;
 
 	if (timing->taget != 5 * timing->lpx)
@@ -127,7 +127,7 @@ int mipi_dphy_timing_validate(struct mipi_dphy_timing *timing,
 	if (timing->tasure < timing->lpx || timing->tasure > 2 * timing->lpx)
 		return -EINVAL;
 
-	if (timing->wakeup < 1000000)
+	if (timing->wakeup < 1000000000)
 		return -EINVAL;
 
 	return 0;
diff --git a/drivers/gpu/drm/tegra/mipi-phy.h b/drivers/gpu/drm/tegra/mipi-phy.h
index 41889a75035c..47a1dc2485de 100644
--- a/drivers/gpu/drm/tegra/mipi-phy.h
+++ b/drivers/gpu/drm/tegra/mipi-phy.h
@@ -13,7 +13,7 @@
  * Alliance Specification for D-PHY, Section 5.9 "Global Operation Timing
  * Parameters".
  *
- * All parameters are specified in nanoseconds.
+ * All parameters are specified in picoseconds.
  */
 struct mipi_dphy_timing {
 	unsigned int clkmiss;

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261222-tegra-dsi-dphy-ps-37047da1dcd0

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

