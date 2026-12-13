From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:43 +0000
Subject: [PATCH 9/9] drm/tests: Use drm_connector_for_each_mode() in the
 HDMI state helper tests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-9-3d30b2915dfa@hsal.es>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1862; i=hugo@hsal.es;
 h=from:subject:message-id; bh=YSr/JUDj2B03NCZJPSb6lLmgRKYEGvSQrjmiYK/1+Mc=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ38ed2JHvk72zsyLyXs1+Fmsz6wd/J05Zr9Byd
 V426xb1k5s6SlkYxLgYZMUUWXRveDKwTJw8M6fo+RKYOaxMIEMYuDgFYCIOIgz/Q6NVLVcpMmxh
 VRW83qxU+rjKKkvZoozp2M6dHP4mark6DP8T6m1fcKo6Z+nscNgzudvAUPnen3UNs8PD0w2iVjg
 ISvIDADFbQz8=
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The mode lookup helpers take mode_config.mutex before they walk
connector->modes. Use drm_connector_for_each_mode() so the loops
assert it

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c b/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
index acfa0932a6dc..b1d24ce4a0c3 100644
--- a/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
+++ b/drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c
@@ -52,7 +52,7 @@ static struct drm_display_mode *find_preferred_mode(struct drm_connector *connec
 
 	mutex_lock(&drm->mode_config.mutex);
 	preferred = list_first_entry_or_null(&connector->modes, struct drm_display_mode, head);
-	list_for_each_entry(mode, &connector->modes, head)
+	drm_connector_for_each_mode(mode, connector)
 		if (mode->type & DRM_MODE_TYPE_PREFERRED)
 			preferred = mode;
 	mutex_unlock(&drm->mode_config.mutex);
@@ -66,7 +66,7 @@ static struct drm_display_mode *find_420_only_mode(struct drm_connector *connect
 	struct drm_display_mode *mode;
 
 	mutex_lock(&drm->mode_config.mutex);
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (drm_mode_is_420_only(&connector->display_info, mode)) {
 			mutex_unlock(&drm->mode_config.mutex);
 			return mode;
@@ -83,7 +83,7 @@ static struct drm_display_mode *find_420_also_mode(struct drm_connector *connect
 	struct drm_display_mode *mode;
 
 	mutex_lock(&drm->mode_config.mutex);
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		if (drm_mode_is_420_also(&connector->display_info, mode)) {
 			mutex_unlock(&drm->mode_config.mutex);
 			return mode;

-- 
2.56.0

