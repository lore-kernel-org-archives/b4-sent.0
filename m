From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 18:39:46 +0500
Subject: [PATCH v4 1/3] drm/amd/display: Restore flip throttling with VRR
 on DCN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-vrr-flips-v4-1-a89a17af9bf2@gmail.com>
References: <20261227-amdgpu-vrr-flips-v4-0-a89a17af9bf2@gmail.com>
In-Reply-To: <20261227-amdgpu-vrr-flips-v4-0-a89a17af9bf2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798378785; l=8058;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=pT5I2qB3yuPBU/MrO9G9Zy6YRHfMESThIc++N0v5CTQ=;
 b=2/D32SXOm2FSNTy1AZNaEJMHp2dJq0uWZ1LnBBS5D3T+uUXs3vA/+sO6EiqLymw9RfF6rsegX
 1tjmqEhWkZhA7xGtszfCfh8b7JPrMm0YQIw57JbNd4XOzuDkrUKopW2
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
while the commit waits for the lock. No VUPDATE has been recorded for the
flip that switches VRR on, so that one always waits for the end of the
vblank, but not longer than the shortest frame takes.

What remains is a flip that passes the check and is too late all the same.
In the last 0.1 ms before the longest frame ends by itself, or before a
vblank that isn't stretched, VUPDATE can come while the flip is being
programmed, or before its interrupt is handled. And a change of the
scaling, the ABM level or the HDR metadata ends the front porch before the
flip of the same commit is programmed.

On a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, flips queued by a
test program 0 and 50 us after the flip event, stuck ones before: 60 and
47 of 140. After: none of 1820 with thirteen delays from 0 to 4 ms.

Fixes: 8382cd234981 ("drm/amd/display: consolidate DCN vblank/flip handling onto vupdate_no_lock")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c  | 75 ++++++++++++++++++++++
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  |  9 +++
 .../amd/display/amdgpu_dm/amdgpu_dm_irq_params.h   |  3 +
 3 files changed, 87 insertions(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
index ba140812fe..66890872b9 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
@@ -4032,6 +4032,70 @@ static void dm_release_self_refresh(struct amdgpu_display_manager *dm,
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
+				 const struct dc_crtc_timing_adjust *adjust,
+				 bool vrr_was_active, bool wait_for_vblank)
+{
+	struct dm_irq_params *params = &acrtc->dm_irq_params;
+	struct drm_crtc *crtc = &acrtc->base;
+	int vpos, hpos, stat;
+	ktime_t timeout;
+	u32 vblank;
+
+	/* It is over sooner than the shortest frame, but don't wait forever */
+	timeout = ktime_add_ns(ktime_get(),
+			       drm_crtc_vblank_crtc(crtc)->framedur_ns);
+
+	for (;;) {
+		/* Repeat if the vblank starts in between */
+		do {
+			vblank = amdgpu_get_vblank_counter_kms(crtc);
+			stat = amdgpu_display_get_crtc_scanoutpos(crtc->dev,
+								  acrtc->crtc_id,
+								  0, &vpos,
+								  &hpos, NULL,
+								  NULL,
+								  &crtc->hwmode);
+		} while (vblank != amdgpu_get_vblank_counter_kms(crtc));
+
+		if (!(stat & DRM_SCANOUTPOS_IN_VBLANK)) {
+			/* This flip ends the next front porch */
+			vblank++;
+			break;
+		}
+
+		if (!wait_for_vblank || ktime_after(ktime_get(), timeout))
+			break;
+
+		/* Nothing is recorded as long as VRR is off */
+		if (vrr_was_active &&
+		    !dm_is_same_vblank(vblank, params->last_vrr_flip_vblank) &&
+		    !dm_is_same_vblank(vblank, READ_ONCE(params->last_vupdate_vblank)))
+			break;
+
+		mutex_unlock(&dm->dc_lock);
+		usleep_range(100, 200);
+		mutex_lock(&dm->dc_lock);
+	}
+
+	/* A flip doesn't end a frame of fixed length, such as those of BTR */
+	if (adjust->v_total_min != adjust->v_total_max)
+		params->last_vrr_flip_vblank = vblank;
+}
+
 static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 				    struct drm_device *dev,
 				    struct amdgpu_display_manager *dm,
@@ -4304,6 +4368,9 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 			 * variable vrr vblank interval for fine-grained flip
 			 * timing control and more opportunity to avoid stutter
 			 * on late submission of flips.
+			 *
+			 * This is only recorded on DCE. For DCN see
+			 * dm_throttle_vrr_flip().
 			 */
 			spin_lock_irqsave(&pcrtc->dev->event_lock, flags);
 			last_flip_vblank = acrtc_attach->dm_irq_params.last_flip_vblank;
@@ -4411,6 +4478,14 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 			spin_unlock_irqrestore(&pcrtc->dev->event_lock, flags);
 		}
 		mutex_lock(&dm->dc_lock);
+		/* Without an event, it can be a cursor ioctl that must not wait */
+		if (pflip_present && amdgpu_ip_version(dm->adev, DCE_HWIP, 0) != 0 &&
+		    acrtc_state->freesync_config.state == VRR_STATE_ACTIVE_VARIABLE)
+			dm_throttle_vrr_flip(dm, acrtc_attach,
+					     &acrtc_state->stream->adjust,
+					     amdgpu_dm_crtc_vrr_active(dm_old_crtc_state) &&
+					     !drm_atomic_crtc_needs_modeset(new_pcrtc_state),
+					     wait_for_vblank && new_pcrtc_state->event);
 		/*
 		 * Tearing (immediate) flips cannot work with panel self-refresh
 		 * features. The event is cleared by
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
index 58470dd5a0..6c7f9f0281 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
@@ -2030,6 +2030,15 @@ static void dm_crtc_high_irq_handler(struct amdgpu_device *adev,
 		    "crtc:%d, vupdate-vrr:%d, planes:%d\n", acrtc->crtc_id,
 		    vrr_active, acrtc->dm_irq_params.active_planes);
 
+	/*
+	 * From now on it is too late for a flip in this vblank, see
+	 * dm_throttle_vrr_flip(). Record that before anyone who waits for the
+	 * vblank is woken up.
+	 */
+	if (is_dcn && vrr_active)
+		WRITE_ONCE(acrtc->dm_irq_params.last_vupdate_vblank,
+			   amdgpu_get_vblank_counter_kms(&acrtc->base));
+
 	/**
 	 * Core vblank handling.
 	 *
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
index 94a3e2f416..df9b0bc0e1 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq_params.h
@@ -31,6 +31,9 @@
 
 struct dm_irq_params {
 	u32 last_flip_vblank;
+	/* For DCN, see dm_throttle_vrr_flip() */
+	u32 last_vupdate_vblank;
+	u32 last_vrr_flip_vblank;
 	struct mod_vrr_params vrr_params;
 	struct dc_stream_state *stream;
 	int active_planes;

-- 
2.56.1

