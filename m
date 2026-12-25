From: Sidharth Saha <ssaha2000@gmail.com>
Date: Fri, 25 Dec 2026 16:16:31 -0700
Subject: [PATCH v3 2/3] drm/vkms: Add KUnit tests for RGB332 and BGR233
 read conversions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-rgb565-test-v3-2-9415d61c3173@gmail.com>
References: <20261225-rgb565-test-v3-0-9415d61c3173@gmail.com>
In-Reply-To: <20261225-rgb565-test-v3-0-9415d61c3173@gmail.com>
To: Louis Chauvet <louis.chauvet@bootlin.com>, 
 Haneen Mohammed <hamohammed.sa@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Melissa Wen <melissa.srw@gmail.com>, Oarora Etimis <oaroraetimis@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Sidharth Saha <ssaha2000@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798240609; l=5234;
 i=ssaha2000@gmail.com; s=20261116; h=from:subject:message-id;
 bh=p7J1kRilQt27OrFRpvP/jg7A47sxlIbItSJw+TBpq3Y=;
 b=GwrOE5X9TtcI70XvpU/QbFBx5ulqpbXlYJxXWg8Xz2rLlhWCXlQlUa07DNfq/5QMn1y8tSXgq
 w6dLW5hDj9lBq02H1w0TQvEymhWdYhsHDAHMCAVdQsS8DcQovnPzMUc
X-Developer-Key: i=ssaha2000@gmail.com; a=ed25519;
 pk=wMWW9xOklVZkO7Yh4yIXvhVVRs/3ROsqgjTt8XBGybI=
X-Endpoint-Received: by B4 Relay for ssaha2000@gmail.com/20261116 with auth_id=1541
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Test argb_u16_from_RGB332() and argb_u16_from_BGR233(), which expand
3/3/2-bit channels to 16 bits, using the same table-driven layout as
the writeback test. The expected values are computed by hand and
include channel values 4-6, where the result must be rounded up.

Make both functions visible to KUnit.

Signed-off-by: Sidharth Saha <ssaha2000@gmail.com>
---
 drivers/gpu/drm/vkms/tests/vkms_format_test.c | 40 +++++++++++++++++++++++++++
 drivers/gpu/drm/vkms/vkms_formats.c           |  6 ++--
 drivers/gpu/drm/vkms/vkms_formats.h           |  2 ++
 3 files changed, 46 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/vkms/tests/vkms_format_test.c b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
index 0cbd524711c2..4364d292b265 100644
--- a/drivers/gpu/drm/vkms/tests/vkms_format_test.c
+++ b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
@@ -353,9 +353,49 @@ static void vkms_format_test_argb_u16_to_packed(struct kunit *test)
 	KUNIT_EXPECT_MEMEQ(test, out, &expected, c->width);
 }
 
+struct u8_read_case {
+	const char *name;
+	struct pixel_argb_u16 (*read)(u8 pixel);   /* which converter to test */
+	u8 in;
+	u16 r, g, b;                               /* expected result */
+};
+
+static const struct u8_read_case u8_read_cases[] = {
+	{ "RGB332/zero",       argb_u16_from_RGB332, 0x00,     0,     0,     0 },
+	{ "RGB332/max",        argb_u16_from_RGB332, 0xff, 65535, 65535, 65535 },
+	{ "RGB332/red-only",   argb_u16_from_RGB332, 0xe0, 65535,     0,     0 },
+	{ "RGB332/green-only", argb_u16_from_RGB332, 0x1c,     0, 65535,     0 },
+	{ "RGB332/blue-only",  argb_u16_from_RGB332, 0x03,     0,     0, 65535 },
+	{ "RGB332/low-steps",  argb_u16_from_RGB332, 0x29,  9362, 18724, 21845 }, /* r=1 g=2 b=1 */
+	{ "RGB332/round-up",   argb_u16_from_RGB332, 0x96, 37449, 46811, 43690 }, /* r=4 g=5 b=2 */
+	{ "RGB332/mixed",      argb_u16_from_RGB332, 0xcc, 56173, 28086,     0 }, /* r=6 g=3 b=0 */
+	{ "BGR233/zero",       argb_u16_from_BGR233, 0x00,     0,     0,     0 },
+	{ "BGR233/max",        argb_u16_from_BGR233, 0xff, 65535, 65535, 65535 },
+	{ "BGR233/red-only",   argb_u16_from_BGR233, 0x07, 65535,     0,     0 },
+	{ "BGR233/green-only", argb_u16_from_BGR233, 0x38,     0, 65535,     0 },
+	{ "BGR233/blue-only",  argb_u16_from_BGR233, 0xc0,     0,     0, 65535 },
+	{ "BGR233/low-steps",  argb_u16_from_BGR233, 0x51,  9362, 18724, 21845 }, /* r=1 g=2 b=1 */
+	{ "BGR233/round-up",   argb_u16_from_BGR233, 0xac, 37449, 46811, 43690 }, /* r=4 g=5 b=2 */
+	{ "BGR233/mixed",      argb_u16_from_BGR233, 0x1e, 56173, 28086,     0 }, /* r=6 g=3 b=0 */
+};
+
+KUNIT_ARRAY_PARAM_DESC(u8_read, u8_read_cases, name);
+
+static void vkms_format_test_argb_u16_from_u8(struct kunit *test)
+{
+	const struct u8_read_case *c = test->param_value;
+	struct pixel_argb_u16 out = c->read(c->in);
+
+	KUNIT_EXPECT_EQ(test, out.r, c->r);
+	KUNIT_EXPECT_EQ(test, out.g, c->g);
+	KUNIT_EXPECT_EQ(test, out.b, c->b);
+	KUNIT_EXPECT_EQ(test, out.a, 0xffff);
+}
+
 static struct kunit_case vkms_format_test_cases[] = {
 	KUNIT_CASE_PARAM(vkms_format_test_yuv_u16_to_argb_u16, yuv_u16_to_argb_u16_gen_params),
 	KUNIT_CASE_PARAM(vkms_format_test_argb_u16_to_packed, packed_write_gen_params),
+	KUNIT_CASE_PARAM(vkms_format_test_argb_u16_from_u8, u8_read_gen_params),
 	{}
 };
 
diff --git a/drivers/gpu/drm/vkms/vkms_formats.c b/drivers/gpu/drm/vkms/vkms_formats.c
index 79e99c330533..ed76d926bb88 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.c
+++ b/drivers/gpu/drm/vkms/vkms_formats.c
@@ -267,17 +267,19 @@ static struct pixel_argb_u16 argb_u16_from_BGR565(const __le16 *pixel)
 				    (bgr_565 >> 11) & 0x1f, 0xffff, 5, 6, 5, 0);
 }
 
-static struct pixel_argb_u16 argb_u16_from_RGB332(u8 pixel)
+VISIBLE_IF_KUNIT struct pixel_argb_u16 argb_u16_from_RGB332(u8 pixel)
 {
 	return channels_to_argb_u16((pixel >> 5) & 0x7, (pixel >> 2) & 0x7,
 				    pixel & 0x3, 0xffff, 3, 3, 2, 0);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_from_RGB332);
 
-static struct pixel_argb_u16 argb_u16_from_BGR233(u8 pixel)
+VISIBLE_IF_KUNIT struct pixel_argb_u16 argb_u16_from_BGR233(u8 pixel)
 {
 	return channels_to_argb_u16(pixel & 0x7, (pixel >> 3) & 0x7,
 				    (pixel >> 6) & 0x3, 0xffff, 3, 3, 2, 0);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_from_BGR233);
 
 static struct pixel_argb_u16 argb_u16_from_gray8(u8 gray)
 {
diff --git a/drivers/gpu/drm/vkms/vkms_formats.h b/drivers/gpu/drm/vkms/vkms_formats.h
index dda4604c95b5..368b778592d4 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.h
+++ b/drivers/gpu/drm/vkms/vkms_formats.h
@@ -18,6 +18,8 @@ struct pixel_argb_u16 argb_u16_from_yuv161616(const struct conversion_matrix *ma
 					      u16 y, u16 channel_1, u16 channel_2);
 void argb_u16_to_RGB565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
 void argb_u16_to_BGR565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
+struct pixel_argb_u16 argb_u16_from_RGB332(u8 pixel);
+struct pixel_argb_u16 argb_u16_from_BGR233(u8 pixel);
 void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
 void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
 #endif

-- 
2.53.0

