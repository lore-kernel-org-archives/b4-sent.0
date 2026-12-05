From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 05 Dec 2026 17:16:08 +0800
Subject: [PATCH 1/2] drm/format-helper: Fix gray2 packing for partial bytes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-patch-drm-format-helper-gray2-v1-1-af4f170ed511@gmail.com>
References: <20261205-patch-drm-format-helper-gray2-v1-0-af4f170ed511@gmail.com>
In-Reply-To: <20261205-patch-drm-format-helper-gray2-v1-0-af4f170ed511@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 dri-devel@lists.freedesktop.org, 
 Marcus Folkesson <marcus.folkesson@gmail.com>, 
 Javier Martinez Canillas <javierm@redhat.com>, 
 =?utf-8?q?Jos=C3=A9_Exp=C3=B3sito?= <jose.exposito89@gmail.com>, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462173; l=1413;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=tlLw2c1jFMWnqzjrOLhZHlYiVmAGqFGe8kdEbXXO0/Q=;
 b=Tb8Cx4CqTi3fbU0dp+hZsXYXxh3NeHctENveMfGHSOBfUoPCsuqyX5BTUrvoJX+1RvbbfNlxW
 v+kvsRVHRGkAhFJyrgyfyIGdxhsXTOmlTMCJjkgV9NOfF6p6dJS6IIR
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_fb_gray8_to_gray2_line() shifts the output byte right by two bits
before inserting each new pixel in bits 7:6. A partial final byte gets
fewer than four shifts, leaving its pixels in the high bits.

For example, in a 125x8 XRGB8888 damage clip starting at (0, 0) on
a 128-column ST7571 panel, a white pixel at column 124 goes into
bits 7:6 (0xc0). The driver reads bits 1:0 and gets gray level zero.

Place each pixel directly at its two-bit offset from the least
significant bits. This preserves the layout of full bytes and leaves
the unused high bits of partial bytes clear.

Fixes: 8bde81ec6842 ("drm/format-helper: introduce drm_fb_xrgb8888_to_gray2()")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 drivers/gpu/drm/drm_format_helper.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/drm_format_helper.c b/drivers/gpu/drm/drm_format_helper.c
index 6cddf05c493b..a83bbfcf5cc6 100644
--- a/drivers/gpu/drm/drm_format_helper.c
+++ b/drivers/gpu/drm/drm_format_helper.c
@@ -1176,9 +1176,8 @@ static void drm_fb_gray8_to_gray2_line(void *dbuf, const void *sbuf, unsigned in
 		u8 byte = 0;
 
 		for (i = 0; i < bits; i++, pixels--) {
-			byte >>= 2;
 			px = (*sbuf8++ * 3 + 127) / 255;
-			byte |= (px &= 0x03) << 6;
+			byte |= (px & 0x03) << (i * 2);
 		}
 		*dbuf8++ = byte;
 	}

-- 
Git-157)

