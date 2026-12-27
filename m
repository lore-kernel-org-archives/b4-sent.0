From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 11:00:00 +0500
Subject: [PATCH v2 1/2] drm/amd/display: Restore flip throttling with VRR
 on DCN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-vrr-flips-v2-1-973f2eac8335@gmail.com>
References: <20261227-amdgpu-vrr-flips-v2-0-973f2eac8335@gmail.com>
In-Reply-To: <20261227-amdgpu-vrr-flips-v2-0-973f2eac8335@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798351200; l=2560;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=5fFQskmpJxsQei6tHq+4IPlCNXzwgP0FEKcWlx5xirw=;
 b=JSBN8zFQ0byDTw3KyH4x7F7KSP1NyM3F9TdD7V7JYOg58e0pL0TaYnLSyQGD1jJFRr7wXFaaM
 CTAxgMgljfuBxoQW9Sh0t25LgWYwf/bs94LwqPQ/BhF7GySO+pgd7nR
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

Since the same commit, DRM counts every vblank on DCN at VUPDATE, before
it wakes up anyone who waits for that vblank and before the flip event is
sent. Wait for the end of the last vblank that it has counted. It doesn't
have to be one with a flip: a flip that comes right after the display has
repeated a frame by itself gets stuck in the same way.

On a Radeon 880M (DCN 3.5) with a 30-120 Hz eDP panel, flips queued by a
test program 0 and 50 us after the flip event, stuck ones before: 60 and
47 of 140. After: none of 1820 with thirteen delays from 0 to 4 ms.

Fixes: 8382cd234981 ("drm/amd/display: consolidate DCN vblank/flip handling onto vupdate_no_lock")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
index ba140812fe..e95cf70871 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
@@ -4306,7 +4306,17 @@ static void amdgpu_dm_commit_planes(struct drm_atomic_commit *state,
 			 * on late submission of flips.
 			 */
 			spin_lock_irqsave(&pcrtc->dev->event_lock, flags);
-			last_flip_vblank = acrtc_attach->dm_irq_params.last_flip_vblank;
+			/*
+			 * DCN doesn't use the pageflip irq, which records that
+			 * vblank. Take the last one that DRM has counted there,
+			 * at VUPDATE: a flip programmed after VUPDATE but in
+			 * the same vblank doesn't end the front porch of the
+			 * next frame early, even if no flip has latched in it.
+			 */
+			if (amdgpu_ip_version(dm->adev, DCE_HWIP, 0) != 0)
+				last_flip_vblank = drm_crtc_vblank_crtc(pcrtc)->last;
+			else
+				last_flip_vblank = acrtc_attach->dm_irq_params.last_flip_vblank;
 			spin_unlock_irqrestore(&pcrtc->dev->event_lock, flags);
 		}
 

-- 
2.56.1

