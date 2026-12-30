From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:48:03 +0200
Subject: [PATCH v2] drm/radeon: fix UVD decode target min size calculation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-11-v2-1-829fa9ae5f68@akamai.com>
X-B4-Tracking: v=1; b=H4sIAKIZNWsC/zWNQQ6CMBBFr0JmbQ0zAQRX3sOwKO0go4GSFomGc
 HcpxOVL3n9/gcBeOMA1WcDzLEHcsAGdEjCdHh6sxG4MlFKBRKUaFaIqbNakJZlWYw6bOnpu5bN
 n7vXB4d082UxxG41OwuT8d/+ZMXr/ZHUkZ1SoMm4rtKa8UJPf9Ev3Ws7G9VCv6/oDILEn7qsAA
 AA=
X-Change-ID: 20261228-p-11-6d4b082cfa15
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642083; l=3571;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=CCKi/81LkKSAjlz48IkZSutQdzJa59ehBCiwry3kVR4=;
 b=Xdt+zZaO70u4wWM8Xo8RLCT6fycGSuX265RFbyaAH3QpBBhhFopYdsQAWg8Z04za3c4EUnGKg
 2DgdrdPIUwgCOFBgburrCqnNLv5Yxp7mjZpr3A1Bztd8yMlelItcyPR
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

radeon_uvd_cs_msg_decode() computes the minimum size of the decode
target as width * height * 3 / 2, but the decoder writes the target with
the pitch from the message, which only has to be at least the width. A
pitch larger than the width therefore passes the check with a buffer
that is too small for what the decoder writes. Width and height are
also not bounded, so the size calculations can overflow 32 bits.

Commit b41c8cb12e20 ("drm/amdgpu: Fix UVD decode image min size
calculation") and commit 05e1387d151f ("drm/amdgpu: Reject UVD message
with dimensions above 4096") fixed this in amdgpu_uvd_cs_msg_decode(),
but not in the radeon copy of the function.

Port both fixes: reject a width or height above 4096 and a pitch above
4096, and compute the minimum decode target size from the pitch.

Also reject a width or height below 16, like amdgpu, but not for VC-1:
for simple and main profile streams Mesa sends the size in macroblocks,
so a 320x240 clip arrives as 20x15.

Found with an AI-assisted code review (Claude Code), not reproduced.
The fix and this message were written with AI assistance.
Compile-tested only; not tested on UVD hardware.

Fixes: f2ba57b5eab8 ("drm/radeon: UVD bringup v8")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
The VC-1 case is from ruvd_end_frame() in Mesa (radeon_uvd.c). The
minimum sizes for simple and main profile are still calculated from the
macroblock counts and stay too small, as before and as in amdgpu. This
patch does not change that.

Changes in v2:
- reject a width or height below 16, except for VC-1 (Sashiko)
- keep rounding the minimum target size up to 1024 bytes (Sashiko)
- Link to v1: https://patch.msgid.link/20261229-p-11-v1-1-4ef91dc872b5@akamai.com
---
 drivers/gpu/drm/radeon/radeon_uvd.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/radeon/radeon_uvd.c b/drivers/gpu/drm/radeon/radeon_uvd.c
index ded5747a58d1..c42df559354a 100644
--- a/drivers/gpu/drm/radeon/radeon_uvd.c
+++ b/drivers/gpu/drm/radeon/radeon_uvd.c
@@ -365,6 +365,17 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 
 	unsigned image_size, tmp, min_dpb_size;
 
+	/* VC-1 simple and main profile streams give the size in macroblocks */
+	unsigned int min_dim = stream_type == 1 ? 1 : 16;
+
+	/* Reject invalid dimensions */
+	if (width < min_dim || height < min_dim ||
+	    width > 4096 || height > 4096) {
+		DRM_ERROR("Invalid UVD decoding dimensions (%ux%u)!\n",
+			  width, height);
+		return -EINVAL;
+	}
+
 	image_size = width * height;
 	image_size += image_size / 2;
 	image_size = ALIGN(image_size, 1024);
@@ -424,7 +435,7 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 		return -EINVAL;
 	}
 
-	if (width > pitch) {
+	if (width > pitch || pitch > 4096) {
 		DRM_ERROR("Invalid UVD decoding target pitch!\n");
 		return -EINVAL;
 	}
@@ -436,7 +447,8 @@ static int radeon_uvd_cs_msg_decode(uint32_t *msg, unsigned buf_sizes[])
 	}
 
 	buf_sizes[0x1] = dpb_size;
-	buf_sizes[0x2] = image_size;
+	/* the decoder writes the target with the pitch, not the width */
+	buf_sizes[0x2] = ALIGN((pitch * height) * 3 / 2, 1024);
 	return 0;
 }
 

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-11-6d4b082cfa15

Best regards,
--  
Shahak Morag <smorag@akamai.com>

