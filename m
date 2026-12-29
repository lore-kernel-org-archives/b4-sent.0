From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:54:16 +0200
Subject: [PATCH] drm/radeon: check VCE image size in create and encode
 commands
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-10-v1-1-7e1cc1ebd3e6@akamai.com>
X-B4-Tracking: v=1; b=H4sIAHetM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQwPdRAtzS5NUs6TkZBNDJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAPH/jSxoAAAA
X-Change-ID: 20261228-p-10-a8794e6bcc41
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Leo Liu <leo.liu@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548855; l=3916;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=AemF4qSIpcBouUJS9RJjRqJuBw5VuRiAa9xTRRBew0U=;
 b=demp8Pih48wp7S0h2gg7lC4Ye7CrBJtXztpV+TvY6+BiMXH2NB81E9gjUVW+CJIAnoZOYB8Ql
 6b2o5+xqxfQDCkvcp29nD3/d4+r3VVLD7BBqvOh5SfycwI5AQOseusL
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

radeon_vce_cs_parse() computes the session image size from the create
command as width * height * 8 * 3 / 2 in 32 bits, without bounds. Large
values wrap the result, possibly to 0, and the size checks of the
context buffer and input surface relocations then accept buffers that
are far too small. The input surface relocations are also checked
against the size of the reference pictures from the create command
instead of the pitch and height of the encode command itself.

Commit 186bfdc4e26d ("drm/amdgpu/vce: fix integer overflow in image
size") and commit 87a841d8c0b7 ("drm/amdgpu: Fix VCE buffer size check
for DPB and input surface") fixed this in amdgpu_vce_ring_parse_cs(),
but the radeon copy of the parser was not changed.

Port both fixes: in the create command, reject a zero or too large
luma pitch, chroma pitch or height (encRefYHeightInQw, in units of 8
lines) and compute the reference picture size from them; in the encode
command, validate the input picture height, luma pitch and chroma pitch
and use them to check the luma and chroma surface relocations.

Found with an AI-assisted code review (Claude Code).
Compile-tested only; not tested on VCE hardware.

Fixes: 2fc5703abda2 ("drm/radeon: check VCE relocation buffer range v3")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/gpu/drm/radeon/radeon_vce.c | 33 ++++++++++++++++++++++++++++-----
 1 file changed, 28 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/radeon/radeon_vce.c b/drivers/gpu/drm/radeon/radeon_vce.c
index ed631c0e5e28..ea956320003d 100644
--- a/drivers/gpu/drm/radeon/radeon_vce.c
+++ b/drivers/gpu/drm/radeon/radeon_vce.c
@@ -559,6 +559,7 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
 	int session_idx = -1;
 	bool destroyed = false, created = false, allocated = false;
 	uint32_t tmp = 0, handle = 0;
+	uint32_t luma_pitch, chroma_pitch, height;
 	uint32_t *size = &tmp;
 	int i, r = 0;
 
@@ -599,9 +600,19 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
 				goto out;
 			}
 
-			*size = radeon_get_ib_value(p, p->idx + 8) *
-				radeon_get_ib_value(p, p->idx + 10) *
-				8 * 3 / 2;
+			luma_pitch = radeon_get_ib_value(p, p->idx + 8);
+			chroma_pitch = radeon_get_ib_value(p, p->idx + 9);
+			height = radeon_get_ib_value(p, p->idx + 10); /* encRefYHeightInQw */
+
+			if (luma_pitch == 0 || chroma_pitch == 0 || height == 0 ||
+			    luma_pitch > 4096 || chroma_pitch > 4096 || height > 2304 / 8) {
+				DRM_ERROR("invalid VCE ref image size: (%u %u)x%u\n",
+					  luma_pitch, chroma_pitch, height * 8);
+				r = -EINVAL;
+				goto out;
+			}
+
+			*size = luma_pitch * height * 8 + chroma_pitch * height * 8 / 2;
 			break;
 
 		case 0x04000001: // config extension
@@ -613,13 +624,25 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
 			break;
 
 		case 0x03000001: // encode
+			height = radeon_get_ib_value(p, p->idx + 13);
+			luma_pitch = radeon_get_ib_value(p, p->idx + 14);
+			chroma_pitch = radeon_get_ib_value(p, p->idx + 15);
+
+			if (luma_pitch == 0 || chroma_pitch == 0 || height == 0 ||
+			    luma_pitch > 4096 || chroma_pitch > 4096 || height > 2304) {
+				DRM_ERROR("invalid VCE image size: (%u %u)x%u\n",
+					  luma_pitch, chroma_pitch, height);
+				r = -EINVAL;
+				goto out;
+			}
+
 			r = radeon_vce_cs_reloc(p, p->idx + 10, p->idx + 9,
-						*size);
+						luma_pitch * height);
 			if (r)
 				goto out;
 
 			r = radeon_vce_cs_reloc(p, p->idx + 12, p->idx + 11,
-						*size / 3);
+						chroma_pitch * height / 2);
 			if (r)
 				goto out;
 			break;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-10-a8794e6bcc41

Best regards,
--  
Shahak Morag <smorag@akamai.com>

