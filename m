From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 21:55:19 +0500
Subject: [PATCH v5 1/3] drm/amd/display: Restore flip throttling with VRR
 on DCN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-vrr-flips-v5-1-9562975b0fbe@gmail.com>
References: <20261227-amdgpu-vrr-flips-v5-0-9562975b0fbe@gmail.com>
In-Reply-To: <20261227-amdgpu-vrr-flips-v5-0-9562975b0fbe@gmail.com>
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Matthew Schwartz <matthew.schwartz@linux.dev>, 
 "Mario Limonciello (AMD)" <superm1@kernel.org>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798390519; l=8865;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=p5sx5DHyvth4+eWj7NYCyaaHNXgSCbncn5wyAA7085k=;
 b=mwgLUDWKLx/xXH9uowbCIqPaipPpiWvOZKeXfkiT904GVu1VH/wn2KzlebBswjYuNHMKPDNF7
 BdpQPl2zqkuDwZa7nlpsgwke5+ex9H0asRBd8YhlCvyqBF0WlMt64yP
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With VRR, a flip that is programmed after VUPDATE but still in the same
vblank does not end the front porch of the next frame early. It is shown
only after the longest frame of the display: after 33 ms instead of 8 ms
on a 30-120 Hz panel.

amdgpu_dm_commit_planes() knows this and waits for the end of the vblank
in last_flip_vblank. dm_pflip_high_irq() used to record that vblank, but
since the commit below it isn't registered on DCN any more. The value
stays 0, and the driver never waits.

Let dm_crtc_high_irq_handler(), which completes the flips on DCN now,
record the vblank of every VUPDATE. That includes frames without a flip:
one that comes right after the display has repeated a frame by itself gets
stuck in the same way.

That is not enough after an immediate flip or an update without an event,
as the next flip can come before VUPDATE then. Both end the front porch,
too, and then it is too late for the next flip. If they come in the front
porch: 473 of 600 ordinary flips up to 50 us later got stuck. If they come
during the picture, the next front porch isn't stretched, and nearly all
ordinary flips got stuck that were programmed between the start of that
vblank and VUPDATE. So record also the vblank whose front porch a flip
ends.

Wait right before programming, with dc_lock held, as VUPDATE can pass
while the commit waits for the lock. What was recorded before VRR was
switched on or before a modeset is old, so the first flip afterwards waits
for the end of the vblank, unless the front porch is stretched already. No
flip waits longer than the shortest frame takes.

What remains is a flip that passes the check and is too late all the same.
In the last 0.1 ms before the longest frame ends by itself, or before a
vblank that isn't stretched, VUPDATE can come while the flip is being
programmed, or before its interrupt is handled. And a change of the
scaling, the ABM level or the HDR metadata ends the front porch before the
flip of the same commit is programmed.

On a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, flips queued by a
test program 0 and 50 us after the flip event, stuck ones before: 60 and
47 of 140. After: none of 1680, and 2 of 10920 with thirteen delays from 0
to 4 ms.

Fixes: 8382cd234981 ("drm/amd/display: consolidate DCN vblank/flip handling onto vupdate_no_lock")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c  | 85 ++++++++++++++++++++++
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  | 12 +++
 .../amd/display/amdgpu_dm/amdgpu_dm_irq_params.h   |  4 +
 3 files changed, 101 insertions(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
index ba140812fe..1352e4da03 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
@@ -4032,6 +4032,79 @@ static void dm_release_self_refresh(struct amdgpu_display_manager *dm,
 		amdgpu_dm_replay_set_event(dm, stream, false, replay_event_hw_programming, false);
 }
 
+static bool dm_is_same_vblank(u32 a, u32 b)
+{
+	/* The hardware counts to 24 bits */
+	return !((a ^ b) & 0xffffff);
+}
+
+/*
+ * With VRR, a flip ends the front porch if it is programmed before VUPDATE. It
+ * is too late for that after VUPDATE, and also when an earlier flip has ended
+ * the front porch, as VUPDATE follows soon. A late flip is shown only after the
+ * longest frame, so wait until the vblank is over. For DCN with dc_lock held.
+ */
+static void dm_throttle_vrr_flip(struct amdgpu_display_manager *dm,
+				 struct amdgpu_crtc *acrtc,
+				 const struct dc_stream_state *stream,
+				 bool wait_for_vblank)
+{
+	struct dm_irq_params *params = &acrtc->dm_irq_params;
+	int vpos, hpos, stat;
+	ktime_t timeout;
+	bool too_late;
+	u32 vblank;
+
+	/* It is over sooner than the shortest frame, but don't wait forever */
+	timeout = ktime_add_ns(ktime_get(),
+			       drm_crtc_vblank_crtc(&acrtc->base)->framedur_ns);
+
+	for (;;) {
+		/* As in amdgpu_get_vblank_counter_kms(), but keep the position */
+		do {
+			vblank = amdgpu_display_vblank_get_counter(dm->adev,
+								   acrtc->crtc_id);
+			stat = amdgpu_display_get_crtc_scanoutpos(dm->ddev,
+								  acrtc->crtc_id,
+								  GET_DISTANCE_TO_VBLANKSTART,
+								  &vpos, &hpos,
+								  NULL, NULL,
+								  &acrtc->base.hwmode);
+		} while (vblank != amdgpu_display_vblank_get_counter(dm->adev,
+								     acrtc->crtc_id));
+
+		/*
+		 * The hardware counts at the end of the front porch. During the
+		 * picture, this flip ends the next one.
+		 */
+		if (vpos >= 0 || !(stat & DRM_SCANOUTPOS_IN_VBLANK))
+			vblank++;
+
+		if (!(stat & DRM_SCANOUTPOS_IN_VBLANK) || !wait_for_vblank ||
+		    ktime_after(ktime_get(), timeout))
+			break;
+
+		/* Without a record, VUPDATE is still to come if it is stretched */
+		if (smp_load_acquire(&params->vupdate_recorded))
+			too_late = dm_is_same_vblank(vblank,
+						     READ_ONCE(params->last_vupdate_vblank));
+		else
+			too_late = vpos <= (int)stream->timing.v_front_porch;
+
+		if (!too_late && !dm_is_same_vblank(vblank, params->last_vrr_flip_vblank))
+			break;
+
+		/* The rest of the vblank is short, but its length isn't known */
+		mutex_unlock(&dm->dc_lock);
+		usleep_range(100, 200);
+		mutex_lock(&dm->dc_lock);
+	}
+
+	/* A flip doesn't end a frame of fixed length, such as those of BTR */
+	if (stream->adjust.v_total_min != stream->adjust.v_total_max)
+		params->last_vrr_flip_vblank = vblank;
+}
+
 static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 				    struct drm_device *dev,
 				    struct amdgpu_display_manager *dm,
@@ -4304,6 +4377,9 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 			 * variable vrr vblank interval for fine-grained flip
 			 * timing control and more opportunity to avoid stutter
 			 * on late submission of flips.
+			 *
+			 * This is only recorded on DCE. For DCN see
+			 * dm_throttle_vrr_flip().
 			 */
 			spin_lock_irqsave(&pcrtc->dev->event_lock, flags);
 			last_flip_vblank = acrtc_attach->dm_irq_params.last_flip_vblank;
@@ -4411,6 +4487,15 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 			spin_unlock_irqrestore(&pcrtc->dev->event_lock, flags);
 		}
 		mutex_lock(&dm->dc_lock);
+		/* VUPDATE isn't recorded without VRR, what is there is old */
+		if (!amdgpu_dm_crtc_vrr_active(dm_old_crtc_state) ||
+		    drm_atomic_crtc_needs_modeset(new_pcrtc_state))
+			WRITE_ONCE(acrtc_attach->dm_irq_params.vupdate_recorded, false);
+		/* Without an event, it can be a cursor ioctl that must not wait */
+		if (pflip_present && amdgpu_ip_version(dm->adev, DCE_HWIP, 0) != 0 &&
+		    acrtc_state->freesync_config.state == VRR_STATE_ACTIVE_VARIABLE)
+			dm_throttle_vrr_flip(dm, acrtc_attach, acrtc_state->stream,
+					     wait_for_vblank && new_pcrtc_state->event);
 		/*
 		 * Tearing (immediate) flips cannot work with panel self-refresh
 		 * features. The event is cleared by
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
index 58470dd5a0..3f32ad7df2 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
@@ -2030,6 +2030,18 @@ static void dm_crtc_high_irq_handler(struct amdgpu_device *adev,
 		    "crtc:%d, vupdate-vrr:%d, planes:%d\n", acrtc->crtc_id,
 		    vrr_active, acrtc->dm_irq_params.active_planes);
 
+	/*
+	 * From now on it is too late for a flip in this vblank, see
+	 * dm_throttle_vrr_flip(). Record that before anyone who waits for the
+	 * vblank is woken up.
+	 */
+	if (is_dcn && vrr_active) {
+		WRITE_ONCE(acrtc->dm_irq_params.last_vupdate_vblank,
+			   amdgpu_get_vblank_counter_kms(&acrtc->base));
+		/* Pairs with smp_load_acquire() in dm_throttle_vrr_flip() */
+		smp_store_release(&acrtc->dm_irq_params.vupdate_recorded, true);
+	}
+
 	/**
 	 * Core vblank handling.
 	 *
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
index 94a3e2f416..b260c1d164 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
@@ -31,6 +31,10 @@
 
 struct dm_irq_params {
 	u32 last_flip_vblank;
+	/* For DCN, see dm_throttle_vrr_flip() */
+	u32 last_vupdate_vblank;
+	u32 last_vrr_flip_vblank;
+	bool vupdate_recorded;
 	struct mod_vrr_params vrr_params;
 	struct dc_stream_state *stream;
 	int active_planes;

-- 
2.56.1

