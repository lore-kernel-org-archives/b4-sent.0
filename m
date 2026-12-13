From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:36 +0000
Subject: [PATCH 2/9] drm/connector: Use drm_connector_for_each_mode() in
 GETCONNECTOR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-2-3d30b2915dfa@hsal.es>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1620; i=hugo@hsal.es;
 h=from:subject:message-id; bh=1jjIZKzoQlaFVVVNpUnYeTn4YcfWxXntx5XAifwQArw=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ38fxtez4mhL5d8/sQt2i6BmnJEuq9ATiy0Ved
 O95ZLb3bH1HKQuDGBeDrJgii+4NTwaWiZNn5hQ9XwIzh5UJZAgDF6cATGT9eUaGFf2LPupW+Cwr
 9HByOP0mYxvLY76KzVGLNp5KvN5j+/gHFyPDu5TWeE4HgUL5Myv7lq78eqdh08S4bgeZZU/2ZcX
 n3JDhBgArxUrZ
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_mode_getconnector() holds mode_config.mutex. Walk connector->modes
with drm_connector_for_each_mode() so the loops assert it

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/drm_connector.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/drm_connector.c b/drivers/gpu/drm/drm_connector.c
index da0b16f25ac4..75e64d5fbbd7 100644
--- a/drivers/gpu/drm/drm_connector.c
+++ b/drivers/gpu/drm/drm_connector.c
@@ -3701,7 +3701,7 @@ int drm_mode_getconnector(struct drm_device *dev, void *data,
 	out_resp->connection = connector->status;
 
 	/* delayed so we get modes regardless of pre-fill_modes state */
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		WARN_ON(mode->expose_to_userspace);
 
 		if (drm_mode_expose_to_userspace(mode, &connector->modes,
@@ -3718,7 +3718,7 @@ int drm_mode_getconnector(struct drm_device *dev, void *data,
 	if ((out_resp->count_modes >= mode_count) && mode_count) {
 		copied = 0;
 		mode_ptr = (struct drm_mode_modeinfo __user *)(unsigned long)out_resp->modes_ptr;
-		list_for_each_entry(mode, &connector->modes, head) {
+		drm_connector_for_each_mode(mode, connector) {
 			if (!mode->expose_to_userspace)
 				continue;
 
@@ -3751,7 +3751,7 @@ int drm_mode_getconnector(struct drm_device *dev, void *data,
 		}
 	} else {
 		/* Clear the tag for the next time around */
-		list_for_each_entry(mode, &connector->modes, head)
+		drm_connector_for_each_mode(mode, connector)
 			mode->expose_to_userspace = false;
 	}
 

-- 
2.56.0

