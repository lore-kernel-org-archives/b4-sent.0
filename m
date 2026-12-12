From: Joshua Horne <hornejd@etsu.edu>
Date: Sat, 12 Dec 2026 11:29:32 -0500
Subject: [PATCH 1/2] drm/amd/display: stop advertising fp16 on DCE 11.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dce11-64bpp-v1-1-ffb9ccb42dd4@etsu.edu>
References: <20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu>
In-Reply-To: <20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu>
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Nicholas Kazlauskas <nicholas.kazlauskas@amd.com>, 
 Mario Kleiner <mario.kleiner.de@gmail.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797093115; l=1873;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=ke613Csi+TSdI6MgmILif5IqO9zInCX6/HNrOjvGu2U=;
 b=WRmLcyGQ9ki+mi+W4FERl6VKb7D1J6Kppr+Vp+pTalOtu9pjCEZc5vriH/PAyxzOOLg6n9nH6
 3rFqLF11p/IAbrgkxZ/GC6t6Zx0ePbsenTNWB+9hDF8tzackmdiK10+
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Carrizo (DCE 11.0) scans out fp16 framebuffers with wrong colors. On an
eDP panel, a color-bar pattern in DRM_FORMAT_XBGR16161616F is shown as
green and black bars, and a gray ramp below it as stripes; in
DRM_FORMAT_XRGB16161616F the screen stays black. The same pattern in
DRM_FORMAT_XRGB8888 is correct, and its per-channel CRTC CRCs differ
from those of both fp16 formats.

DC programs the plane with GRPH_DEPTH 3, GRPH_FORMAT 0, float prescale
and the line buffer at 30 bpp. Changing GRPH_FORMAT, the prescale, the
input gamma mode, the color expansion mode, the endian swap, the DCP
clock gating or the line buffer depth from debugfs while the frame was
shown gave no correct picture.

fp16 was enabled on DCE 8, 10 and 11.0 together; that commit says it was
verified on DCE 8 and assumed to work on DCE 10 and 11. Stop advertising
it on DCE 11.0, which covers Carrizo and Stoney (Stoney not tested). The
16 bpc unorm formats show the same problem; dc_plane_cap has no field
for them, so they are handled separately in amdgpu_dm.

Fixes: 4b6b7437b19d ("drm/amd/display: Enable fp16 also on DCE-8/10/11.")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
 drivers/gpu/drm/amd/display/dc/resource/dce110/dce110_resource.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/display/dc/resource/dce110/dce110_resource.c b/drivers/gpu/drm/amd/display/dc/resource/dce110/dce110_resource.c
index 19252b25bce0..a0298686ce27 100644
--- a/drivers/gpu/drm/amd/display/dc/resource/dce110/dce110_resource.c
+++ b/drivers/gpu/drm/amd/display/dc/resource/dce110/dce110_resource.c
@@ -408,7 +408,7 @@ static const struct dc_plane_cap plane_cap = {
 		.pixel_format_support = {
 				.argb8888 = true,
 				.nv12 = false,
-				.fp16 = true
+				.fp16 = false
 		},
 
 		.max_upscale_factor = {

-- 
2.56.1

