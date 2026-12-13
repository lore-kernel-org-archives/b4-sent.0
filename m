From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:35 +0000
Subject: [PATCH 1/9] drm/connector: Add drm_connector_for_each_mode()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-1-3d30b2915dfa@hsal.es>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2298; i=hugo@hsal.es;
 h=from:subject:message-id; bh=JKHqg5OMNipcN3YDMNUICGXlNgXAZhU0v5utbzB8BIw=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ3ye6rUoVN+ZSst/07ODOqc/E/i58nDyh19Ts0
 jcZuTu+QnM7SlkYxLgYZMUUWXRveDKwTJw8M6fo+RKYOaxMIEMYuDgFYCKHrRkZVsiJh+9POxkY
 tvHT0cAL1bKuDMrTXzF1nxc1T54bUXfiLsN/D/knS03ObrbZff9wNrdiT/jEkElBD1w6wvTn9Z1
 7b5zKDABmKEgp
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add drm_connector_for_each_mode(), which asserts mode_config.mutex
with lockdep like drm_client_for_each_modeset(), and
drm_connector_assert_modes_held() for callers that use
list_empty() or list_first_entry()

Suggested-by: Ville Syrjälä <ville.syrjala@linux.intel.com>
Link: https://lore.kernel.org/r/auh8pUx_kXUYSdZ8@intel.com
Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 include/drm/drm_connector.h | 28 +++++++++++++++++++++++++++-
 1 file changed, 27 insertions(+), 1 deletion(-)

diff --git a/include/drm/drm_connector.h b/include/drm/drm_connector.h
index 2f9dd780809f..c5d20bc830c7 100644
--- a/include/drm/drm_connector.h
+++ b/include/drm/drm_connector.h
@@ -2433,7 +2433,8 @@ struct drm_connector {
 	/**
 	 * @modes:
 	 * Modes available on this connector (from fill_modes() + user).
-	 * Protected by &drm_mode_config.mutex.
+	 * Protected by &drm_mode_config.mutex. Walk it with
+	 * drm_connector_for_each_mode(), which asserts the lock.
 	 */
 	struct list_head modes;
 
@@ -3062,4 +3063,29 @@ int drm_connector_attach_color_format_property(struct drm_connector *connector,
 	drm_for_each_encoder_mask(encoder, (connector)->dev, \
 				  (connector)->possible_encoders)
 
+/**
+ * drm_connector_assert_modes_held - check that the mode list of a connector is locked
+ * @connector: &struct drm_connector pointer
+ *
+ * Asserts with lockdep that the caller holds &drm_mode_config.mutex, which
+ * protects &drm_connector.modes
+ */
+#define drm_connector_assert_modes_held(connector) \
+	lockdep_assert_held(&(connector)->dev->mode_config.mutex)
+
+/**
+ * drm_connector_for_each_mode - iterate over the modes of a connector
+ * @mode: &struct drm_display_mode pointer used as cursor
+ * @connector: &struct drm_connector pointer
+ *
+ * Iterates over &drm_connector.modes. The caller must hold
+ * &drm_mode_config.mutex. The loop body must not remove @mode from the list
+ */
+#define drm_connector_for_each_mode(mode, connector) \
+	for (({ drm_connector_assert_modes_held(connector); }), \
+	     mode = list_first_entry(&(connector)->modes, \
+				     struct drm_display_mode, head); \
+	     !list_entry_is_head(mode, &(connector)->modes, head); \
+	     mode = list_next_entry(mode, head))
+
 #endif

-- 
2.56.0

