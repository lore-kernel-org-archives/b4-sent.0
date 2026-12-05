From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 05 Dec 2026 17:16:09 +0800
Subject: [PATCH 2/2] drm/tests: Add a gray2 partial-byte regression test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-patch-drm-format-helper-gray2-v1-2-af4f170ed511@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462173; l=4240;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=bh0P7IgRCjlsQx3zqYfQSS0LsfUWNFrAyNU2rrzXGcI=;
 b=vYNqicu3mWs4+0ncsZIGNKLwHR6X2YqACRE+5xDiNP1qIDoNZPFPQH8/ceQ8j5EdmsZcm/Q5N
 k4FLdzTP1RMAKjveciOobmIeyuDIsSgscuVq9aBXQOinKMw+eCru6i9
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add KUnit coverage for drm_fb_xrgb8888_to_gray2() for tails of one
to three pixels, including scanlines shorter than one packed byte.
Check the pixel order and verify that unused high bits are cleared
in a buffer prefilled with 0xff.

Cover the default pitch and a padded destination pitch with a clipped
color source. The expected bytes check BT.601 conversion with nonzero
X bytes, and include the row padding. Check a trailing guard byte to
catch writes past the destination rows.

Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 drivers/gpu/drm/tests/drm_format_helper_test.c | 78 ++++++++++++++++++++++++++
 1 file changed, 78 insertions(+)

diff --git a/drivers/gpu/drm/tests/drm_format_helper_test.c b/drivers/gpu/drm/tests/drm_format_helper_test.c
index 981dada8f3a8..043b66d5e8f1 100644
--- a/drivers/gpu/drm/tests/drm_format_helper_test.c
+++ b/drivers/gpu/drm/tests/drm_format_helper_test.c
@@ -1118,6 +1118,83 @@ static void drm_test_fb_xrgb8888_to_mono(struct kunit *test)
 	KUNIT_EXPECT_MEMEQ(test, buf, result->expected, dst_size);
 }
 
+struct convert_gray2_case {
+	const char *name;
+	struct drm_rect clip;
+	unsigned int dst_pitch;
+	u8 expected[8];
+};
+
+static const struct convert_gray2_case convert_gray2_cases[] = {
+	{
+		.name = "five_pixels",
+		.clip = DRM_RECT_INIT(0, 0, 5, 2),
+		.expected = { 0xe4, 0x03, 0x1b, 0x02 },
+	},
+	{
+		.name = "six_pixels",
+		.clip = DRM_RECT_INIT(0, 0, 6, 2),
+		.expected = { 0xe4, 0x07, 0x1b, 0x0e },
+	},
+	{
+		.name = "seven_pixels_clipped_with_padding",
+		.clip = DRM_RECT_INIT(1, 1, 7, 2),
+		.dst_pitch = 4,
+		.expected = {
+			0x86, 0x07, 0xff, 0xff,
+			0xc9, 0x36, 0xff, 0xff,
+		},
+	},
+	{
+		.name = "three_pixels",
+		.clip = DRM_RECT_INIT(2, 0, 3, 2),
+		.expected = { 0x3e, 0x21 },
+	},
+};
+
+KUNIT_ARRAY_PARAM_DESC(convert_gray2, convert_gray2_cases, name);
+
+static void drm_test_fb_xrgb8888_to_gray2(struct kunit *test)
+{
+	static const u32 xrgb8888_src[] = {
+		0x11000000, 0x22555555, 0x33aaaaaa, 0x44ffffff,
+		0x55ffffff, 0x66555555, 0x77aaaaaa, 0x88ffffff,
+
+		0x99ffffff, 0xaaaaaaaa, 0xbb555555, 0xcc000000,
+		0xddaaaaaa, 0xeeffffff, 0xff555555, 0x12000000,
+
+		0x21000000, 0x32ff0000, 0x4300ff00, 0x540000ff,
+		0x65ffff00, 0x7600ffff, 0x87ff00ff, 0x98ffffff,
+	};
+	const struct convert_gray2_case *params = test->param_value;
+	const unsigned int *dst_pitch = params->dst_pitch ? &params->dst_pitch : NULL;
+	struct drm_framebuffer fb = {
+		.format = drm_format_info(DRM_FORMAT_XRGB8888),
+		.pitches = { 8 * sizeof(xrgb8888_src[0]) },
+	};
+	struct iosys_map dst, src;
+	size_t dst_size;
+	__le32 *xrgb8888;
+	u8 *buf;
+
+	dst_size = conversion_buf_size(DRM_FORMAT_R2, params->dst_pitch, &params->clip, 0);
+	KUNIT_ASSERT_GT(test, dst_size, 0);
+	KUNIT_ASSERT_LE(test, dst_size, sizeof(params->expected));
+
+	buf = kunit_kmalloc(test, dst_size + 1, GFP_KERNEL);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, buf);
+	memset(buf, 0xff, dst_size + 1);
+	iosys_map_set_vaddr(&dst, buf);
+
+	xrgb8888 = cpubuf_to_le32(test, xrgb8888_src, ARRAY_SIZE(xrgb8888_src));
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, xrgb8888);
+	iosys_map_set_vaddr(&src, xrgb8888);
+
+	drm_fb_xrgb8888_to_gray2(&dst, dst_pitch, &src, &fb, &params->clip, &fmtcnv_state);
+	KUNIT_EXPECT_MEMEQ(test, buf, params->expected, dst_size);
+	KUNIT_EXPECT_EQ(test, buf[dst_size], 0xff);
+}
+
 static void drm_test_fb_swab(struct kunit *test)
 {
 	const struct convert_xrgb8888_case *params = test->param_value;
@@ -1720,6 +1797,7 @@ static struct kunit_case drm_format_helper_test_cases[] = {
 	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_xrgb2101010, convert_xrgb8888_gen_params),
 	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_argb2101010, convert_xrgb8888_gen_params),
 	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_mono, convert_xrgb8888_gen_params),
+	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_gray2, convert_gray2_gen_params),
 	KUNIT_CASE_PARAM(drm_test_fb_swab, convert_xrgb8888_gen_params),
 	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_xbgr8888, convert_xrgb8888_gen_params),
 	KUNIT_CASE_PARAM(drm_test_fb_xrgb8888_to_abgr8888, convert_xrgb8888_gen_params),

-- 
Git-157)

