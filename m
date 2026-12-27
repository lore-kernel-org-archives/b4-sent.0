From: Dmitry Bakhmatov <desmitry@gmail.com>
Date: Sun, 27 Dec 2026 21:58:09 +0500
Subject: [PATCH] drm/amd/display: Keep the cursor out of an unchanged color
 pipeline
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-amdgpu-cursor-pipeline-v1-1-e45424d17117@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm0iJZHoVYiL+SlYAsOkdYwJ4
 e6OuvwW7+1grMIGt2YH5ZeYbKmiPTUQHi5NjBKrgc50aYl6dGuccsFQ1DbFLJkXSYxX7jsfR9+
 5SFDjrDzK+zce7n9b8TOH5/cGx/EBhPAgHHoAAAA=
X-Change-ID: 20261227-amdgpu-cursor-pipeline-9e73bdfb3ad2
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Alex Hung <alex.hung@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798390688; l=3145;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=dQNJ4NKNZbGOWK/ZlQHHcsB0uvm006WJL/1tsl6E35w=;
 b=/UpUQF8GfRX4i3/Fk4LgiYqpjNqkprWg82tZl3YCw8UKmGephD61/Y5KqZUl1K4BM4xpadz9g
 LaHFWELbfT/CjfOGjVzbEUUC9OKztHEFdQFn43XYfNEuYuyWu5ueHPT
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A cursor in native mode goes through the color pipeline of the plane below
it. amdgpu_dm_crtc_get_cursor_mode() therefore picks overlay mode while a
pipeline is active. But dm_plane_color_pipeline_active() only looks at the
colorops in the commit, and userspace doesn't have to add those that it
doesn't change.

So when a hidden cursor is enabled again over such a plane, the mode is
picked anew, the pipeline looks inactive, and the cursor ends up in native
mode. Its colors are wrong until the next commit that touches the pipeline:
with a pipeline that decodes, converts and encodes, its dark parts become
light.

Add the colorops of the planes to the commit before looking at them.

Seen with a compositor that scans out a fullscreen window with a color
pipeline and hides an idle cursor, on a Radeon 880M (DCN 3.5). With this
change, the CRC of the CRTC is the same before the cursor is hidden and
after it is back.

Fixes: d3a549f4df78 ("drm/amd/display: Use overlay cursor when color pipeline is active")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Dmitry Bakhmatov <desmitry@gmail.com>
---
Tested on a Lenovo XiaoXin Pro 14 (83LR, Radeon 880M, DCN 3.5, eDP) with
7.4.0. A compositor scans out a fullscreen window with a color pipeline,
and the cursor is hidden and shown again eight times. The CRC of the CRTC
with the cursor was the same all eight times. Without the change I only saw the light cursor by eye and
have no CRC of it.

Only the cursor over the primary plane was tested, not with overlay planes
or on other generations of DCN.

KUnit tests of amdgpu_dm on a79543c10b2: they pass and fail as without the
change.

Investigated and written with the help of Claude Code (Claude Opus 5.6).
---
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_cursor.c | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_cursor.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_cursor.c
index 7c66aef3c8..adc2a52e63 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_cursor.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_cursor.c
@@ -403,6 +403,22 @@ int amdgpu_dm_crtc_get_cursor_mode(struct amdgpu_device *adev,
 	if (!cursor_state->fb)
 		return 0;
 
+	/* A commit only contains the colorops that userspace has touched. Add the
+	 * others, or a pipeline that has been active before looks inactive and a
+	 * native cursor goes through it.
+	 */
+	for_each_new_plane_in_state(state, plane, plane_state, i) {
+		int ret;
+
+		if ((drm_plane_mask(plane) & crtc_state->plane_mask) == 0 ||
+		    !plane_state->color_pipeline)
+			continue;
+
+		ret = drm_atomic_add_affected_colorops(state, plane);
+		if (ret)
+			return ret;
+	}
+
 	/* For all planes in descending z-order (all of which are below cursor
 	 * as per zpos definitions), check their scaling and format
 	 */

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-amdgpu-cursor-pipeline-9e73bdfb3ad2

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

