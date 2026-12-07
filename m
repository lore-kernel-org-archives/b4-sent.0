From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 07 Dec 2026 16:38:30 -0600
Subject: [PATCH] drm/radeon/r600_cs: Fix u32 overflow in color buffer size
 check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l2243-v1-1-dbf41afc94b0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGU1F2sC/yXMQQ5AMBBA0avIrDXRIairiEXLYBCkRSTi7orlW
 /x/gSPL5KAILrB0sONl9pBhAHWv544EN96AEaYSo0yMZu/EhJjEwiitUEmZp0kDPlgttXx+s7L
 67XYzUL29B7jvBz/+895uAAAA
X-Change-ID: 20261207-kbug-l2243-b9a92911864d
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jerome Glisse <jglisse@redhat.com>, 
 =?utf-8?q?Marek_Ol=C5=A1=C3=A1k?= <maraeo@gmail.com>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796683109; l=3718;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=HtUDgpEi4oHnusytrYMpBPqWZIbVzkytTHKKVo22q/8=;
 b=GUPXiM+Cl4QeMpBMbCntPGxeP3rUVySRNeov/B7Pns4Bp4rsKJMexXCmIJEimrc+CHkcOarmq
 IJdjEXDMZjuA/jjIJ8SuTH4MSurBBmqSt4Jatjfl7SHNnF3tLPx/PDq
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

r600_cs_track_validate_cb() computes the color buffer size from
userspace-controlled pitch, height, format, sample count and slice
count in a u32. With a large surface and 4 or 8 samples, or with many
slices, the product wraps, so an undersized BO passes the check and
the GPU can render past its end. Compute the size in a u64.

Found by a static analysis tool.

Fixes: 285484e2d55e ("drm/radeon: add support for evergreen/ni tiling informations v11")
Fixes: fcdeefe4df5c ("drm/radeon: fix checking of MSAA renderbuffers on r600-r700")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/gpu/drm/radeon/r600_cs.o; no new warnings.
- checkpatch.pl --strict: no errors; the only warning is the spelling of
  'informations' in the subject that a Fixes: tag quotes, which has to
  stay as committed.
---
 drivers/gpu/drm/radeon/r600_cs.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/radeon/r600_cs.c b/drivers/gpu/drm/radeon/r600_cs.c
index 17b2ff2387aa..9d5bfc59ad76 100644
--- a/drivers/gpu/drm/radeon/r600_cs.c
+++ b/drivers/gpu/drm/radeon/r600_cs.c
@@ -351,7 +351,7 @@ static int r600_cs_track_validate_cb(struct radeon_cs_parser *p, int i)
 	struct r600_cs_track *track = p->track;
 	u32 slice_tile_max, tmp;
 	u32 height, height_align, pitch, pitch_align, depth_align;
-	u64 base_offset, base_align;
+	u64 base_offset, base_align, size;
 	struct array_mode_checker array_check;
 	volatile u32 *ib = p->ib.ptr;
 	unsigned array_mode;
@@ -426,20 +426,20 @@ static int r600_cs_track_validate_cb(struct radeon_cs_parser *p, int i)
 	}
 
 	/* check offset */
-	tmp = r600_fmt_get_nblocksy(format, height) * r600_fmt_get_nblocksx(format, pitch) *
-	      r600_fmt_get_blocksize(format) * nsamples;
+	size = (u64)r600_fmt_get_nblocksy(format, height) * r600_fmt_get_nblocksx(format, pitch) *
+	       r600_fmt_get_blocksize(format) * nsamples;
 	switch (array_mode) {
 	default:
 	case V_0280A0_ARRAY_LINEAR_GENERAL:
 	case V_0280A0_ARRAY_LINEAR_ALIGNED:
-		tmp += track->cb_color_view[i] & 0xFF;
+		size += track->cb_color_view[i] & 0xFF;
 		break;
 	case V_0280A0_ARRAY_1D_TILED_THIN1:
 	case V_0280A0_ARRAY_2D_TILED_THIN1:
-		tmp += G_028080_SLICE_MAX(track->cb_color_view[i]) * tmp;
+		size += G_028080_SLICE_MAX(track->cb_color_view[i]) * size;
 		break;
 	}
-	if ((tmp + track->cb_color_bo_offset[i]) > radeon_bo_size(track->cb_color_bo[i])) {
+	if ((size + track->cb_color_bo_offset[i]) > radeon_bo_size(track->cb_color_bo[i])) {
 		if (array_mode == V_0280A0_ARRAY_LINEAR_GENERAL) {
 			/* the initial DDX does bad things with the CB size occasionally */
 			/* it rounds up height too far for slice tile max but the BO is smaller */
@@ -449,9 +449,9 @@ static int r600_cs_track_validate_cb(struct radeon_cs_parser *p, int i)
 			 */
 		} else {
 			dev_warn_once(p->dev,
-				      "%s offset[%d] %d %llu %d %lu too big (%d %d) (%d %d %d)\n",
+				      "%s offset[%d] %d %llu %llu %lu too big (%d %d) (%d %d %d)\n",
 				      __func__, i, array_mode,
-				      track->cb_color_bo_offset[i], tmp,
+				      track->cb_color_bo_offset[i], size,
 				      radeon_bo_size(track->cb_color_bo[i]),
 				      pitch, height, r600_fmt_get_nblocksx(format, pitch),
 				      r600_fmt_get_nblocksy(format, height),

---
base-commit: 43ddf7887581fc59f762454741f2c69177f763a3
change-id: 20261207-kbug-l2243-b9a92911864d

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

