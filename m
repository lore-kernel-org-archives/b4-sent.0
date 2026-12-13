From: Joshua Horne <hornejd@etsu.edu>
Date: Sat, 12 Dec 2026 19:34:03 -0500
Subject: [PATCH] drm/amd/display: fix XRGB16161616F scanout on DCE
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dce-argb16161616f-v1-1-f52667a5f09c@etsu.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRQROuIhbVDsYCaRFJ07sr8
 lbf4v0BPDkmD20WwNHFnrc1QeYZmFmvEwm2yYAFKokShTUktJsGqf6NQpWNNnWDVUka0m93NPL
 9Nbv+tz+HhczxhiDGB55AlcN1AAAA
X-Change-ID: 20261212-dce-argb16161616f-639ac59243ea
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797122050; l=5244;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=bV8RF6+eW+tTrbKCgne0xckPMd7xvKCk/zH+H059zFA=;
 b=yfG6kltVhAS26PHXbMWN3XTMtlsZaKuKD6erGn8PJBErXsNo+h6SdN5Z2oBkS/eWl/QbPuBfx
 9CxiDaPyGCOBn7AxHoGHHrB0e2dFJi6QYM0NQyX/siJGHVEvo1UzOfb
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

DRM_FORMAT_XRGB16161616F and DRM_FORMAT_ARGB16161616F map to
SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F, which the DCE code handles only
in part:

- dce110_prescale_params() has no case for it, so the prescale scale
  stays 0 while prescale is enabled, and every channel is multiplied by
  0. On Carrizo (DCE 11.0) the screen stays black and the per-channel
  CRTC CRCs are 0.
- program_grph_pixel_format() selects float prescale and signed channels
  only for ABGR16161616F, so ARGB16161616F is prescaled as unsigned
  fixed point.
- populate_initial_data() counts 4 bytes per pixel for it instead of 8,
  so the bandwidth calculation of DCE 11 and 12 assumes half the memory
  traffic of the plane.

Handle ARGB16161616F as ABGR16161616F in all three places. The two
formats differ only in channel order, which program_grph_pixel_format()
sets through the crossbar.

DC advertises the fp16 formats on every DCE version except DCE 6.

Fixes: 4562236b3bc0 ("drm/amd/dc: Add dc display driver (v2)")
Fixes: 492548dcb045 ("drm/amd/display: Support FP16 pixel format")
Signed-off-by: Joshua Horne <hornejd@etsu.edu>
---
Sashiko pointed out the missing prescale case [2] in its review of the
DCE 11.0 64 bpp series [1]; the other two places came up while checking
where DC handles ABGR16161616F but not ARGB16161616F.

I could only test on Carrizo (DCE 11.0), where fp16 does not scan out
correctly for any channel order, so the series in [1] stops advertising
it there. On an A10-8700P (ASUS X555DA) with an eDP panel, on v7.4-rc3
with only this patch applied, XRGB16161616F and ARGB16161616F now show
the same kind of wrong colors as XBGR16161616F instead of a black
screen (their per-channel CRTC CRCs go from 0 to the R and B values of
XBGR16161616F), on display pipes 0 and 1, and XBGR16161616F and
XRGB8888 give the same CRCs as before. The run had KASAN and lockdep
enabled and showed no reports.

fp16 scanout is reported to work on DCE 8 and DCE 11.2 (4b6b7437b19d,
fa63ed81705a). I have no DCE 8, 10, 11.2 or 12 hardware, so a test of
XRGB16161616F on one of them would be welcome.

I used an AI coding assistant (Claude Code) for this patch. It wrote
the code, the commit message and a draft of these notes, and wrote and
ran the test scripts on my hardware. I reviewed the patch and the test
results, and I am responsible for it.

[1] https://lore.kernel.org/amd-gfx/20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu/
[2] https://lore.kernel.org/amd-gfx/sashiko-outbox-265804@kernel.org/
---
 drivers/gpu/drm/amd/display/dc/basics/dce_calcs.c         | 2 ++
 drivers/gpu/drm/amd/display/dc/dce/dce_mem_input.c        | 2 +-
 drivers/gpu/drm/amd/display/dc/hwss/dce110/dce110_hwseq.c | 1 +
 3 files changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/amd/display/dc/basics/dce_calcs.c b/drivers/gpu/drm/amd/display/dc/basics/dce_calcs.c
index 1ff1a6c23c65..0ae2a471eb5c 100644
--- a/drivers/gpu/drm/amd/display/dc/basics/dce_calcs.c
+++ b/drivers/gpu/drm/amd/display/dc/basics/dce_calcs.c
@@ -2863,6 +2863,7 @@ static void populate_initial_data(
 			break;
 		case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616:
 		case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616:
+		case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F:
 		case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616F:
 			data->bytes_per_pixel[num_displays + 4] = 8;
 			break;
@@ -2968,6 +2969,7 @@ static void populate_initial_data(
 				break;
 			case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616:
 			case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616:
+			case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F:
 			case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616F:
 				data->bytes_per_pixel[num_displays + 4] = 8;
 				break;
diff --git a/drivers/gpu/drm/amd/display/dc/dce/dce_mem_input.c b/drivers/gpu/drm/amd/display/dc/dce/dce_mem_input.c
index 4f1b8b2750d9..290ffc8f0d37 100644
--- a/drivers/gpu/drm/amd/display/dc/dce/dce_mem_input.c
+++ b/drivers/gpu/drm/amd/display/dc/dce/dce_mem_input.c
@@ -618,11 +618,11 @@ static void program_grph_pixel_format(
 		grph_depth = 2;
 		grph_format = 1;
 		break;
+	case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F:
 	case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616F:
 		sign = 1;
 		floating = 1;
 		fallthrough;
-	case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F: /* shouldn't this get float too? */
 	case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616:
 	case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616:
 		grph_depth = 3;
diff --git a/drivers/gpu/drm/amd/display/dc/hwss/dce110/dce110_hwseq.c b/drivers/gpu/drm/amd/display/dc/hwss/dce110/dce110_hwseq.c
index 3db6a408129d..9d88aad44f81 100644
--- a/drivers/gpu/drm/amd/display/dc/hwss/dce110/dce110_hwseq.c
+++ b/drivers/gpu/drm/amd/display/dc/hwss/dce110/dce110_hwseq.c
@@ -280,6 +280,7 @@ static void dce110_prescale_params(struct ipp_prescale_params *prescale_params,
 		break;
 	case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616:
 	case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616:
+	case SURFACE_PIXEL_FORMAT_GRPH_ARGB16161616F:
 	case SURFACE_PIXEL_FORMAT_GRPH_ABGR16161616F:
 		prescale_params->scale = 0x2000;
 		break;

---
base-commit: 64181d5f84b51a3f80b7667ae468891de18a5eb9
change-id: 20261212-dce-argb16161616f-639ac59243ea

