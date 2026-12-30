From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:48:30 +0200
Subject: [PATCH v2] drm/radeon: check VCE image size in create and encode
 commands
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-10-v2-1-d5203618ec88@akamai.com>
X-B4-Tracking: v=1; b=H4sIAL0ZNWsC/zWNyw6CMBBFf4XM2hqmEh6u+A/DogyjjAZKWiQa0
 n+3QFye5NxzV/DshD1ckxUcL+LFjhH0KQHqzfhgJV1k0KnOUetSTQpTZcqiyjhviTKEqE6O7/L
 ZM7fmYP9un0zztt2MXvxs3Xf/WXDz/snqSC6oUBWMRMhtd+G8Ni8zGDmTHaAJIfwAcMn84KsAA
 AA=
X-Change-ID: 20261228-p-10-a8794e6bcc41
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Leo Liu <leo.liu@amd.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642109; l=6108;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=zMto58ZWSpCDw7wDC9ifJABiUz0jWEH60ZyfqZy8WdA=;
 b=jGzqiC/ntLOJRqkkz48jz54U6UQ6J+ZGsod6/RkbwZXRIkoQZ2YNfUzSeM4Tl2AFpB2JmzOh1
 unrkpbb0hoaD9d43IkIRR0HXQO7KOrqR2rW0UIi1bRZF/tvJTMRa4G2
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
and use them to check the luma and chroma surface relocations. Round the
chroma size up for an odd height.

Also check that every command fits in the IB and is long enough for the
fields that are read from it. A short command at the end of the IB made
the parser read and write past it.

Found with an AI-assisted code review (Claude Code), not reproduced.
The fix and this message were written with AI assistance.
Compile-tested only; not tested on VCE hardware.

Fixes: d93f79376f21 ("drm/radeon: initial VCE support v4")
Fixes: 2fc5703abda2 ("drm/radeon: check VCE relocation buffer range v3")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
All commands that Mesa 24.3.0 sends for firmware 40.2.2
(radeon_vce_40_2_2.c) are at least as long as the new minimums.

Changes in v2:
- check the command length against the IB and the fields that are read;
  without this radeon_vce_cs_reloc() could also write past the IB
  (Sashiko)
- round the chroma size up for an odd height (Sashiko)
- print the reference height without multiplying it (Sashiko)
- Link to v1: https://patch.msgid.link/20261229-p-10-v1-1-7e1cc1ebd3e6@akamai.com
---
 drivers/gpu/drm/radeon/radeon_vce.c | 69 ++++++++++++++++++++++++++++++++-----
 1 file changed, 61 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/radeon/radeon_vce.c b/drivers/gpu/drm/radeon/radeon_vce.c
index ed631c0e5e28..96e82159e89e 100644
--- a/drivers/gpu/drm/radeon/radeon_vce.c
+++ b/drivers/gpu/drm/radeon/radeon_vce.c
@@ -548,6 +548,26 @@ static int radeon_vce_validate_handle(struct radeon_cs_parser *p,
 	return -EINVAL;
 }
 
+/* number of dwords radeon_vce_cs_parse() reads from a command */
+static uint32_t radeon_vce_cmd_min_dw(uint32_t cmd)
+{
+	switch (cmd) {
+	case 0x00000001: // session
+		return 3;
+	case 0x01000001: // create
+		return 11;
+	case 0x03000001: // encode
+		return 16;
+	case 0x05000001: // context buffer
+	case 0x05000005: // feedback buffer
+		return 4;
+	case 0x05000004: // video bitstream buffer
+		return 5;
+	default:
+		return 2;
+	}
+}
+
 /**
  * radeon_vce_cs_parse - parse and validate the command stream
  *
@@ -559,14 +579,25 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
 	int session_idx = -1;
 	bool destroyed = false, created = false, allocated = false;
 	uint32_t tmp = 0, handle = 0;
+	uint32_t luma_pitch, chroma_pitch, height;
 	uint32_t *size = &tmp;
 	int i, r = 0;
 
 	while (p->idx < p->chunk_ib->length_dw) {
-		uint32_t len = radeon_get_ib_value(p, p->idx);
-		uint32_t cmd = radeon_get_ib_value(p, p->idx + 1);
+		uint32_t left = p->chunk_ib->length_dw - p->idx;
+		uint32_t len, cmd;
+
+		if (left < 2) {
+			DRM_ERROR("truncated VCE command!\n");
+			r = -EINVAL;
+			goto out;
+		}
+
+		len = radeon_get_ib_value(p, p->idx);
+		cmd = radeon_get_ib_value(p, p->idx + 1);
 
-		if ((len < 8) || (len & 3)) {
+		if ((len < 8) || (len & 3) || len / 4 > left ||
+		    len / 4 < radeon_vce_cmd_min_dw(cmd)) {
 			DRM_ERROR("invalid VCE command length (%d)!\n", len);
 			r = -EINVAL;
 			goto out;
@@ -599,9 +630,19 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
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
+				DRM_ERROR("invalid VCE ref image size: (%u %u)x%u*8\n",
+					  luma_pitch, chroma_pitch, height);
+				r = -EINVAL;
+				goto out;
+			}
+
+			*size = luma_pitch * height * 8 + chroma_pitch * height * 8 / 2;
 			break;
 
 		case 0x04000001: // config extension
@@ -613,13 +654,25 @@ int radeon_vce_cs_parse(struct radeon_cs_parser *p)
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
+						chroma_pitch * DIV_ROUND_UP(height, 2));
 			if (r)
 				goto out;
 			break;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-10-a8794e6bcc41

Best regards,
--  
Shahak Morag <smorag@akamai.com>

