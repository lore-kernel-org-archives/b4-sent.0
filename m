From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:55:00 +0200
Subject: [PATCH] drm/radeon: fix UVD decode target min size calculation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-11-v1-1-4ef91dc872b5@akamai.com>
X-B4-Tracking: v=1; b=H4sIAKOtM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdQ0NdsxSTJAMLo+S0RENTJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAKdPcSdoAAAA
X-Change-ID: 20261228-p-11-6d4b082cfa15
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jerome Glisse <jglisse@redhat.com>
Cc: =?utf-8?q?Christian_K=C3=B6nig?= <deathsimple@vodafone.de>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548899; l=2662;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=Q5GQZgKWConCCLC+bgIoBjNt98n++nnaMXfi1N8vdZg=;
 b=z6CaMNGt0vBVWgKrFa685aAZjyuYAGURz2AmQQCZPYIm4IT77ahjgi+n6yfST/iRTTYJxZDx2
 zSTbgs2TdrVDZrpPeQ0zkj9vePfLgM5tkxSoc6OpW0KMynhNbmhYsGi
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

radeon_uvd_cs_msg_decode() checks the decode target buffer against
width * height * 3 / 2, but the decoder writes the target with the
pitch from the message, which only has to be at least the width. A
pitch larger than the width therefore passes the check with a buffer
that is too small for what the decoder writes. Width and height are
also not bounded, so the size calculations can overflow 32 bits.

Commit b41c8cb12e20 ("drm/amdgpu: Fix UVD decode image min size
calculation") and commit 05e1387d151f ("drm/amdgpu: Reject UVD message
with dimensions above 4096") fixed this in amdgpu_uvd_cs_msg_decode(),
but not in the radeon copy of the function.

Port both fixes: reject a width or height above 4096 and a pitch above
4096, and compute the minimum decode target size from the pitch.

Found with an AI-assisted code review (Claude Code).
Compile-tested only; not tested on UVD hardware.

Fixes: f2ba57b5eab8 ("drm/radeon: UVD bringup v8")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/gpu/drm/radeon/radeon_uvd.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/radeon/radeon_uvd.c b/drivers/gpu/drm/radeon/radeon_uvd.c
index ded5747a58d1..b353782cbb0d 100644
--- a/drivers/gpu/drm/radeon/radeon_uvd.c
+++ b/drivers/gpu/drm/radeon/radeon_uvd.c
@@ -365,6 +365,13 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 
 	unsigned image_size, tmp, min_dpb_size;
 
+	/* Reject dimensions that could overflow the size calculations */
+	if (width > 4096 || height > 4096) {
+		DRM_ERROR("Invalid UVD decoding dimensions (%ux%u)!\n",
+			  width, height);
+		return -EINVAL;
+	}
+
 	image_size = width * height;
 	image_size += image_size / 2;
 	image_size = ALIGN(image_size, 1024);
@@ -424,7 +431,7 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 		return -EINVAL;
 	}
 
-	if (width > pitch) {
+	if (width > pitch || pitch > 4096) {
 		DRM_ERROR("Invalid UVD decoding target pitch!\n");
 		return -EINVAL;
 	}
@@ -436,7 +443,8 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 	}
 
 	buf_sizes[0x1] = dpb_size;
-	buf_sizes[0x2] = image_size;
+	/* the decoder writes the target with the pitch, not the width */
+	buf_sizes[0x2] = (pitch * height) * 3 / 2;
 	return 0;
 }
 

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-11-6d4b082cfa15

Best regards,
--  
Shahak Morag <smorag@akamai.com>

