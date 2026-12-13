From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:41 +0000
Subject: [PATCH 7/9] drm/client: Assert mode_config.mutex when reading
 connector->modes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-7-3d30b2915dfa@hsal.es>
References: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
In-Reply-To: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Joonas Lahtinen <joonas.lahtinen@linux.intel.com>, 
 Tvrtko Ursulin <tursulin@ursulin.net>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org, 
 =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Inki Dae <inki.dae@samsung.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Yannick Fertre <yannick.fertre@foss.st.com>, 
 Raphael Gallais-Pou <raphael.gallais-pou@foss.st.com>, 
 Philippe Cornu <philippe.cornu@foss.st.com>, 
 Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Alex Deucher <alexander.deucher@amd.com>, amd-gfx@lists.freedesktop.org, 
 Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3025; i=hugo@hsal.es;
 h=from:subject:message-id; bh=lz65f7uM+v+HaaWWU7V0hilDO/Nyhv0okw4Bk+r90T4=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ30v87Mt932Z7YoM0n8oSFY29m9LCd84xjTtjp
 vWx7sRUDrOOUhYGMS4GWTFFFt0bngwsEyfPzCl6vgRmDisTyBAGLk4BmEj7bUaG5VHbC1/c3rLk
 wQfevRIcV2uW7GGWZCnbc8dIeoVD/JWd8owMczdcfpOlzC1YdLT/SdfiTcJhgj4MYSuWPteO3X3
 yUtwsHgB60kha
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_client_modeset_probe() holds mode_config.mutex while it picks
modes. Use drm_connector_for_each_mode() in the loops and
drm_connector_assert_modes_held() in drm_connector_first_mode() so the
helpers assert it

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/drm_client_modeset.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/drm_client_modeset.c b/drivers/gpu/drm/drm_client_modeset.c
index 122ca1bf98e6..731aaa34efa7 100644
--- a/drivers/gpu/drm/drm_client_modeset.c
+++ b/drivers/gpu/drm/drm_client_modeset.c
@@ -125,7 +125,7 @@ drm_connector_get_tiled_mode(struct drm_connector *connector)
 {
 	const struct drm_display_mode *mode;
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (mode->hdisplay == connector->tile_h_size &&
 		    mode->vdisplay == connector->tile_v_size)
 			return mode;
@@ -138,7 +138,7 @@ drm_connector_fallback_non_tiled_mode(struct drm_connector *connector)
 {
 	const struct drm_display_mode *mode;
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (mode->hdisplay == connector->tile_h_size &&
 		    mode->vdisplay == connector->tile_v_size)
 			continue;
@@ -152,7 +152,7 @@ drm_connector_preferred_mode(struct drm_connector *connector, int width, int hei
 {
 	const struct drm_display_mode *mode;
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (mode->hdisplay > width ||
 		    mode->vdisplay > height)
 			continue;
@@ -165,6 +165,8 @@ drm_connector_preferred_mode(struct drm_connector *connector, int width, int hei
 static const struct drm_display_mode *
 drm_connector_first_mode(struct drm_connector *connector)
 {
+	drm_connector_assert_modes_held(connector);
+
 	return list_first_entry_or_null(&connector->modes,
 					struct drm_display_mode, head);
 }
@@ -182,7 +184,7 @@ drm_connector_pick_cmdline_mode(struct drm_connector *connector)
 	 * list.
 	 */
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (mode->type & DRM_MODE_TYPE_USERDEF)
 			return mode;
 	}
@@ -198,7 +200,7 @@ drm_connector_pick_cmdline_mode(struct drm_connector *connector)
 
 	prefer_non_interlace = !cmdline_mode->interlace;
 again:
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		/* check width/height */
 		if (mode->hdisplay != cmdline_mode->xres ||
 		    mode->vdisplay != cmdline_mode->yres)
@@ -356,7 +358,7 @@ static bool drm_client_target_cloned(struct drm_device *dev,
 		if (!enabled[i])
 			continue;
 
-		list_for_each_entry(mode, &connectors[i]->modes, head) {
+		drm_connector_for_each_mode(mode, connectors[i]) {
 			if (drm_mode_match(mode, dmt_mode,
 					   DRM_MODE_MATCH_TIMINGS |
 					   DRM_MODE_MATCH_CLOCK |

-- 
2.56.0

