From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:42 +0000
Subject: [PATCH 8/9] drm/i915/display: Use drm_connector_for_each_mode() in
 debugfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-8-3d30b2915dfa@hsal.es>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=944; i=hugo@hsal.es;
 h=from:subject:message-id; bh=XArPg1o3ChpAgrbmRVvZVDXOGwDy9hHChmREhRPzO20=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ3zNm22R/3sdWvPjhuq8cStNvlLZ/23Fr/0/p5
 XtErU/c3TO5o5SFQYyLQVZMkUX3hicDy8TJM3OKni+BmcPKBDKEgYtTACay7AnD/5x1512WvuX+
 tkUyW0zsU/nnFz8FU3VfH9zd9VVb4GSAmxkjwxXX+2vZTEOMXnG5pnscf2Ca7TLTbvvy9Ba3q4X
 9DSkdDABkEExr
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

i915_display_info() holds mode_config.mutex through
drm_modeset_lock_all() when intel_connector_info() walks
connector->modes. Use drm_connector_for_each_mode() so the loop
asserts it

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/i915/display/intel_display_debugfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/i915/display/intel_display_debugfs.c b/drivers/gpu/drm/i915/display/intel_display_debugfs.c
index 3e302f23f247..a591f983d5ce 100644
--- a/drivers/gpu/drm/i915/display/intel_display_debugfs.c
+++ b/drivers/gpu/drm/i915/display/intel_display_debugfs.c
@@ -292,7 +292,7 @@ static void intel_connector_info(struct seq_file *m,
 	intel_panel_info(m, intel_connector);
 
 	seq_printf(m, "\tmodes:\n");
-	list_for_each_entry(mode, &connector->modes, head)
+	drm_connector_for_each_mode(mode, connector)
 		intel_seq_print_mode(m, 2, mode);
 }
 

-- 
2.56.0

