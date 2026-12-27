From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 12:23:55 +0500
Subject: [PATCH v3 1/2] drm/amd/display: Restore flip throttling with VRR
 on DCN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-vrr-flips-v3-1-84bec8993cd8@gmail.com>
References: <20261227-amdgpu-vrr-flips-v3-0-84bec8993cd8@gmail.com>
In-Reply-To: <20261227-amdgpu-vrr-flips-v3-0-84bec8993cd8@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798356235; l=4139;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=3d9nMFD1Yh5QyPsie7yx39r60RAvVrIjRkuVoD6w9q4=;
 b=gwakYE6zwAj/d/8j/RPNBTf4XAGb3nT4yQ00/s38w+fK0sIkd7O+ugvj7QXCX2rgK2A2XlXfc
 +saOQCGaZazDoccx8QPb3ihR3EUy0SXijvr+Vir79HIH/2/FB3d0Kvd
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

Record the vblank in dm_crtc_high_irq_handler(), which completes the flips
on DCN now, before it wakes up anyone who waits for that vblank. Do it at
every VUPDATE and not only for a flip: one that comes right after the
display has repeated a frame by itself gets stuck in the same way.

amdgpu_dm_commit_planes() may send the event of a flip before the handler
has run, so record the vblank there as well. An immediate flip needs it,
too: it ends the front porch, and without this 473 of 600 ordinary flips
that came up to 50 us after one got stuck.

On a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, flips queued by a
test program 0 and 50 us after the flip event, stuck ones before: 60 and
47 of 140. After: none of 1820 with thirteen delays from 0 to 4 ms.

Fixes: 8382cd234981 ("drm/amd/display: consolidate DCN vblank/flip handling onto vupdate_no_lock")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c     | 13 +++++++++++++
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c | 16 ++++++++++++++++
 2 files changed, 29 insertions(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
index ba140812fe..eda476de66 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
@@ -4565,6 +4565,19 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 		if ((immediate_flip || flip_latched_during_prog) &&
 		    acrtc_attach->pflip_status == AMDGPU_FLIP_SUBMITTED &&
 		    acrtc_attach->event) {
+			/*
+			 * The next flip can come as soon as the event is sent,
+			 * and the VUPDATE handler may not have run yet. An
+			 * immediate flip ends the front porch, too, and the
+			 * next one has to wait until that vblank is over. A
+			 * full update can end in the front porch of a later
+			 * frame, but by then the handler has run.
+			 */
+			if (vrr_active &&
+			    acrtc_state->update_type == UPDATE_TYPE_FAST)
+				acrtc_attach->dm_irq_params.last_flip_vblank =
+					amdgpu_get_vblank_counter_kms(pcrtc);
+
 			drm_crtc_accurate_vblank_count(&acrtc_attach->base);
 			drm_crtc_send_vblank_event(&acrtc_attach->base,
 						   acrtc_attach->event);
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
index 58470dd5a0..4d43f6c308 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
@@ -2030,6 +2030,22 @@ static void dm_crtc_high_irq_handler(struct amdgpu_device *adev,
 		    "crtc:%d, vupdate-vrr:%d, planes:%d\n", acrtc->crtc_id,
 		    vrr_active, acrtc->dm_irq_params.active_planes);
 
+	/*
+	 * With VRR, a flip that is programmed after VUPDATE but in the same
+	 * vblank does not end the front porch of the next frame early, and is
+	 * shown only after the longest frame of the display. Let
+	 * amdgpu_dm_commit_planes() wait for the end of this vblank, also when
+	 * no flip has latched in it. Record it before anyone who waits for the
+	 * vblank is woken up.
+	 */
+	if (is_dcn) {
+		spin_lock_irqsave(&adev_to_drm(adev)->event_lock, flags);
+		if (acrtc->dm_irq_params.vrr_params.supported)
+			acrtc->dm_irq_params.last_flip_vblank =
+				amdgpu_get_vblank_counter_kms(&acrtc->base);
+		spin_unlock_irqrestore(&adev_to_drm(adev)->event_lock, flags);
+	}
+
 	/**
 	 * Core vblank handling.
 	 *

-- 
2.56.1

