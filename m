From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:38 +0000
Subject: [PATCH 4/9] drm/probe-helper: Use drm_connector_for_each_mode()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-4-3d30b2915dfa@hsal.es>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1743; i=hugo@hsal.es;
 h=from:subject:message-id; bh=t87GylkbAqZlesZHPdVGzZILaXlsLS6brSOEdkKxOqM=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ30vuqNf92nNQ+/NqpsM2zK0HbIs1kiq//2Btj
 rHMuVrAdqejlIVBjItBVkyRRfeGJwPLxMkzc4qeL4GZw8oEMoSBi1MAJhKsw/A/hvnJ8iO+JW79
 PmIPElnVjKs0pGqMD+jOX+xVG1Vt/H8Cw/9UvcawGxNLAq4meHj9+HEy9ZWcaPBTzxuveyt3Cc+
 uK+QGACz8R84=
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_helper_probe_single_connector_modes() and
__drm_helper_update_and_validate() run under mode_config.mutex. Walk
connector->modes with drm_connector_for_each_mode() so lockdep checks
it, not only the WARN_ON() at the start of the probe

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/drm_probe_helper.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/drm_probe_helper.c b/drivers/gpu/drm/drm_probe_helper.c
index 856b40fdaac4..65c8b1db9dcc 100644
--- a/drivers/gpu/drm/drm_probe_helper.c
+++ b/drivers/gpu/drm/drm_probe_helper.c
@@ -460,7 +460,7 @@ static int __drm_helper_update_and_validate(struct drm_connector *connector,
 	if (connector->stereo_allowed)
 		mode_flags |= DRM_MODE_FLAG_3D_MASK;
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (mode->status != MODE_OK)
 			continue;
 
@@ -582,7 +582,7 @@ int drm_helper_probe_single_connector_modes(struct drm_connector *connector,
 		WARN_ON(ret < 0);
 
 	/* set all old modes to the stale state */
-	list_for_each_entry(mode, &connector->modes, head)
+	drm_connector_for_each_mode(mode, connector)
 		mode->status = MODE_STALE;
 
 	old_status = connector->status;
@@ -714,7 +714,7 @@ int drm_helper_probe_single_connector_modes(struct drm_connector *connector,
 	drm_dbg_kms(dev, "[CONNECTOR:%d:%s] probed modes:\n",
 		    connector->base.id, connector->name);
 
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		drm_mode_set_crtcinfo(mode, CRTC_INTERLACE_HALVE_V);
 		drm_dbg_kms(dev, "Probed mode: " DRM_MODE_FMT "\n",
 			    DRM_MODE_ARG(mode));

-- 
2.56.0

