From: "David R. Hedges" <linuxdev844@thelittleman.net>
Date: Tue, 29 Dec 2026 14:20:13 -0600
Subject: [PATCH v2 4/6] drm/nouveau/kms/nv50-: don't drive outputs at 0 bpc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-nouveau-dp-fixes-v2-4-bd8c7074ad9e@thelittleman.net>
References: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
In-Reply-To: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dave Airlie <airlied@redhat.com>, Ben Skeggs <bskeggs@nvidia.com>, 
 Lyude Paul <lyude.paul@maintainer.cc>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 "David R. Hedges" <linuxdev844@thelittleman.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798575663; l=3520;
 i=linuxdev844@thelittleman.net; s=20261103; h=from:subject:message-id;
 bh=PRKZnnDeDSN5+8wRGRnsFHHifgTOcsiSHgH1e/zeIRU=;
 b=jYngnOvzHdkopa0Ng3uP0tRAKwVdK1X4H8W/HHKcNczZWJ2nA9CdagIYRHsE6MNpP1xFO5/hv
 ToqSnum408xD5liBToau66sZNItTXj8upGIDY9VnKFIaHXkvFOh9zkR
X-Developer-Key: i=linuxdev844@thelittleman.net; a=ed25519;
 pk=Cynzuei/w0GLdh3LuNJdvH7aaszLrHSxY5UyujS7l+g=
X-Endpoint-Received: by B4 Relay for linuxdev844@thelittleman.net/20261103 with auth_id=1397
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

->detect() replaces the connector's EDID on every probe, which resets
display_info.bpc, and leaves it at 0 if the EDID doesn't give a colour
depth or couldn't be read.  A default is only filled back in by
nouveau_connector_detect_depth(), from ->get_modes(), so if userspace
commits a modeset after a probe from the HPD worker and before it next
fetches the mode list, nv50_outp_atomic_check() sets or.bpc to 0.

For DP, nouveau_dp_train() then computes a minimum link rate of 0, and
nv50_sor_dp_watermark_sst() computes 0 symbols per line and fires

  WARNING: drivers/gpu/drm/nouveau/dispnv50/disp.c:1678 at nv50_sor_dp_watermark_sst.isra.0+0x2ab/0x2c0 [nouveau]

This was seen on a GA102 right after "DDC responded, but no EDID for
DP-3" from the HPD worker, while replugging a DP monitor.

Fall back to the defaults nouveau_connector_detect_depth() starts from
when the connector doesn't provide a value: 6 bpc for eDP and LVDS
panels and 8 bpc for everything else.  On LVDS, 6 bpc leaves the choice
between 18 and 24 bits to the VBIOS straps, as 0 did.  Do the same in
nv50_msto_atomic_check(), which takes or.bpc from the MST connector the
same way.  Calling nouveau_connector_detect_depth() from ->detect()
instead isn't an option, as for LVDS it depends on the native mode that
->get_modes() sets up.

Fixes: ac2d9275f371 ("drm/nouveau/kms/nv50-: Store the bpc we're using in nv50_head_atom")
Cc: stable@vger.kernel.org
Link: https://gitlab.freedesktop.org/drm/nouveau/-/work_items/515
Signed-off-by: David R. Hedges <linuxdev844@thelittleman.net>
---
 drivers/gpu/drm/nouveau/dispnv50/disp.c | 25 +++++++++++++++++++++++--
 1 file changed, 23 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/dispnv50/disp.c b/drivers/gpu/drm/nouveau/dispnv50/disp.c
index 7634147c01ac..7d592f2b1886 100644
--- a/drivers/gpu/drm/nouveau/dispnv50/disp.c
+++ b/drivers/gpu/drm/nouveau/dispnv50/disp.c
@@ -402,6 +402,27 @@ nv50_outp_atomic_fix_depth(struct drm_encoder *encoder, struct drm_crtc_state *c
 	}
 }
 
+/* ->detect() replaces the EDID on every probe, which leaves display_info.bpc
+ * at 0 if the EDID doesn't give a colour depth, until ->get_modes() has
+ * nouveau_connector_detect_depth() fill in a default.  Fall back to the
+ * defaults it starts from.  On LVDS, 6 bpc leaves the choice between 18 and
+ * 24 bits to the VBIOS straps.
+ */
+static u8
+nv50_outp_bpc(struct drm_connector *connector)
+{
+	if (connector->display_info.bpc)
+		return connector->display_info.bpc;
+
+	switch (connector->connector_type) {
+	case DRM_MODE_CONNECTOR_eDP:
+	case DRM_MODE_CONNECTOR_LVDS:
+		return 6;
+	default:
+		return 8;
+	}
+}
+
 static int
 nv50_outp_atomic_check(struct drm_encoder *encoder,
 		       struct drm_crtc_state *crtc_state,
@@ -418,7 +439,7 @@ nv50_outp_atomic_check(struct drm_encoder *encoder,
 		return ret;
 
 	if (crtc_state->mode_changed || crtc_state->connectors_changed)
-		asyh->or.bpc = connector->display_info.bpc;
+		asyh->or.bpc = nv50_outp_bpc(connector);
 
 	/* We might have to reduce the bpc */
 	nv50_outp_atomic_fix_depth(encoder, crtc_state);
@@ -988,7 +1009,7 @@ nv50_msto_atomic_check(struct drm_encoder *encoder,
 	if (!state->duplicated) {
 		const int clock = crtc_state->adjusted_mode.clock;
 
-		asyh->or.bpc = connector->display_info.bpc;
+		asyh->or.bpc = nv50_outp_bpc(connector);
 		asyh->dp.pbn = drm_dp_calc_pbn_mode(clock, asyh->or.bpc * 3 << 4);
 	}
 

-- 
2.55.0

