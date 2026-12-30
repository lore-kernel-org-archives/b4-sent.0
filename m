From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Wed, 30 Dec 2026 11:23:06 +0500
Subject: [PATCH v7 1/3] drm/amdgpu: Don't cut the scanout position to 13
 bits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-amdgpu-vrr-flips-v7-1-6fc6881b138c@gmail.com>
References: <20261230-amdgpu-vrr-flips-v7-0-6fc6881b138c@gmail.com>
In-Reply-To: <20261230-amdgpu-vrr-flips-v7-0-6fc6881b138c@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798611785; l=1981;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=hylkIa0kptBOwzC2wItLwKRF2AaO59gFFWSB4TkSyuQ=;
 b=LmDPEwfdagvooNhdvRi9NpvD5BIeEo2U8JOsveTtX2cZuaqjGpUNdnWYFEmx7Ld6HIJdBQ7HE
 Va7Nlz7URQpA5AbSLyFjj4vuZZm6L9ndegRfmSQg5T4VtbOT34zMC4t
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

DCN counts the lines with 15 bits, and a frame that VRR stretches can have
more than 8191 of them: 3840x2160 at 240 Hz has over 11000 at 48 Hz. But
amdgpu_display_get_crtc_scanoutpos() takes only 13 bits, the width of the
registers in old versions of DCE. Line 9000 is read as line 808, as if the
picture was being sent. The vblank counter goes back by one then, and a
flip that comes too late to end the front porch is not throttled.

All positions come from dm_crtc_get_scanoutpos() now, which packs two
values of 16 bits. Take all the bits.

Found by sashiko in a review of the next patch, which needs it. I could
only compile it: the longest frame of my display has 7680 lines.

Fixes: d38ceaf99ed0 ("drm/amdgpu: add core driver (v4)")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
 drivers/gpu/drm/amd/amdgpu/amdgpu_display.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/amd/amdgpu/amdgpu_display.c b/drivers/gpu/drm/amd/amdgpu/amdgpu_display.c
index 2a54ca66c7..1d8cd66f97 100644
--- a/drivers/gpu/drm/amd/amdgpu/amdgpu_display.c
+++ b/drivers/gpu/drm/amd/amdgpu/amdgpu_display.c
@@ -1208,15 +1208,15 @@ int amdgpu_display_get_crtc_scanoutpos(struct drm_device *dev,
 	/* preempt_enable_rt() should go right here in PREEMPT_RT patchset. */
 
 	/* Decode into vertical and horizontal scanout position. */
-	*vpos = position & 0x1fff;
-	*hpos = (position >> 16) & 0x1fff;
+	*vpos = position & 0xffff;
+	*hpos = position >> 16;
 
 	/* Valid vblank area boundaries from gpu retrieved? */
 	if (vbl > 0) {
 		/* Yes: Decode. */
 		ret |= DRM_SCANOUTPOS_ACCURATE;
-		vbl_start = vbl & 0x1fff;
-		vbl_end = (vbl >> 16) & 0x1fff;
+		vbl_start = vbl & 0xffff;
+		vbl_end = vbl >> 16;
 	} else {
 		/* No: Fake something reasonable which gives at least ok results. */
 		vbl_start = mode->crtc_vdisplay;

-- 
2.56.1

