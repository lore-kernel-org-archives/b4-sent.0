From: Sidharth Saha <ssaha2000@gmail.com>
Date: Wed, 30 Dec 2026 22:32:59 -0700
Subject: [PATCH v4 1/3] drm/vkms: Add KUnit tests for packed RGB writeback
 conversions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-rgb565-test-v4-1-df36eee3529b@gmail.com>
References: <20261230-rgb565-test-v4-0-df36eee3529b@gmail.com>
In-Reply-To: <20261230-rgb565-test-v4-0-df36eee3529b@gmail.com>
To: Louis Chauvet <louis.chauvet@bootlin.com>, 
 Haneen Mohammed <hamohammed.sa@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Melissa Wen <melissa.srw@gmail.com>, Oarora Etimis <oaroraetimis@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Sidharth Saha <ssaha2000@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798695183; l=9081;
 i=ssaha2000@gmail.com; s=20261116; h=from:subject:message-id;
 bh=EuaZRfeKJQii68mpVjOyfIHz1zkRt1+hRm2aIZbyLRo=;
 b=f8nugN55dTDf3EO3Eg1UBYYRxTNrElMnxyRvYZ9bykBI75/Fc1lfJ9zZu9n4rXFrAItwuuDPk
 fEiJolTYek1D3pb7NS2zXMG1VlR7vV1y3C+NErqg028UbPzK/pPTqab
X-Developer-Key: i=ssaha2000@gmail.com; a=ed25519;
 pk=wMWW9xOklVZkO7Yh4yIXvhVVRs/3ROsqgjTt8XBGybI=
X-Endpoint-Received: by B4 Relay for ssaha2000@gmail.com/20261116 with auth_id=1541
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a table-driven test for the RGB565, BGR565, RGB332 and BGR233
writeback conversions. Each row names the converter, its input and the
expected packed value, so a new format only needs new rows.

The RGB565 rounding fixed in commit ab87f558dcfb ("drm/vkms: Fix RGB565
pixel conversion") was lost once in a refactor and restored by
commit 13d8b253a899 ("drm/vkms: make argb_u16_to_RGB565 round
resulting values"). The below-step and above-step rows guard it.

Make the four converters visible to KUnit.

Reviewed-by: Louis Chauvet <louis.chauvet@bootlin.com>
Acked-by: Oarora Etimis <oaroraetimis@gmail.com>
Signed-off-by: Sidharth Saha <ssaha2000@gmail.com>
---
 drivers/gpu/drm/vkms/tests/vkms_format_test.c | 89 +++++++++++++++++++++++++++
 drivers/gpu/drm/vkms/vkms_formats.c           | 12 ++--
 drivers/gpu/drm/vkms/vkms_formats.h           |  4 ++
 3 files changed, 101 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/vkms/tests/vkms_format_test.c b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
index bbb1ad18c99f..9fb48defc423 100644
--- a/drivers/gpu/drm/vkms/tests/vkms_format_test.c
+++ b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
@@ -265,8 +265,97 @@ KUNIT_ARRAY_PARAM(yuv_u16_to_argb_u16, yuv_u16_to_argb_u16_cases,
 		  vkms_format_test_yuv_u16_to_argb_u16_case_desc
 );
 
+struct packed_write_case {
+	const char *name;
+	pixel_write_t write;
+	struct pixel_argb_u16 in;
+	u16 expected;
+	size_t width;
+};
+
+static const struct packed_write_case packed_write_cases[] = {
+	{ "RGB565/zero", argb_u16_to_RGB565,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0 }, 0x0000, 2 },
+	{ "RGB565/max", argb_u16_to_RGB565,
+	  { .a = 0xffff, .r = 0xffff, .g = 0xffff, .b = 0xffff }, 0xffff, 2 },
+	{ "RGB565/midpoint", argb_u16_to_RGB565,	/* r=16, g=32, b=16 */
+	  { .a = 0xffff, .r = 0x8000, .g = 0x8000, .b = 0x8000 }, 0x8410, 2 },
+	{ "RGB565/below-step", argb_u16_to_RGB565,	/* r=0, g=0, b=0 */
+	  { .a = 0xffff, .r = 1057, .g = 0, .b = 0 }, 0x0000, 2 },
+	{ "RGB565/above-step", argb_u16_to_RGB565,	/* r=1, g=0, b=0 */
+	  { .a = 0xffff, .r = 1058, .g = 0, .b = 0 }, 0x0800, 2 },
+	{ "RGB565/distinct", argb_u16_to_RGB565,	/* r=31, g=32, b=0 */
+	  { .a = 0xffff, .r = 0xffff, .g = 0x8000, .b = 0 }, 0xfc00, 2 },
+	{ "BGR565/zero", argb_u16_to_BGR565,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0 }, 0x0000, 2 },
+	{ "BGR565/max", argb_u16_to_BGR565,
+	  { .a = 0xffff, .r = 0xffff, .g = 0xffff, .b = 0xffff }, 0xffff, 2 },
+	{ "BGR565/midpoint", argb_u16_to_BGR565,	/* r=16, g=32, b=16 */
+	  { .a = 0xffff, .r = 0x8000, .g = 0x8000, .b = 0x8000 }, 0x8410, 2 },
+	{ "BGR565/below-step", argb_u16_to_BGR565,	/* r=0, g=0, b=0 */
+	  { .a = 0xffff, .r = 1057, .g = 0, .b = 0 }, 0x0000, 2 },
+	{ "BGR565/above-step", argb_u16_to_BGR565,	/* r=1, g=0, b=0 */
+	  { .a = 0xffff, .r = 1058, .g = 0, .b = 0 }, 0x0001, 2 },
+	{ "BGR565/distinct", argb_u16_to_BGR565,	/* r=31, g=32, b=0 */
+	  { .a = 0xffff, .r = 0xffff, .g = 0x8000, .b = 0 }, 0x041f, 2 },
+	{ "RGB332/zero", argb_u16_to_RGB332,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0 }, 0x00, 1 },
+	{ "RGB332/max", argb_u16_to_RGB332,
+	  { .a = 0xffff, .r = 0xffff, .g = 0xffff, .b = 0xffff }, 0xff, 1 },
+	{ "RGB332/red-only", argb_u16_to_RGB332,
+	  { .a = 0xffff, .r = 0xffff, .g = 0, .b = 0 }, 0xe0, 1 },
+	{ "RGB332/green-only", argb_u16_to_RGB332,
+	  { .a = 0xffff, .r = 0, .g = 0xffff, .b = 0 }, 0x1c, 1 },
+	{ "RGB332/blue-only", argb_u16_to_RGB332,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0xffff }, 0x03, 1 },
+	{ "RGB332/midpoint", argb_u16_to_RGB332,	/* r=4, g=4, b=2 */
+	  { .a = 0xffff, .r = 0x8000, .g = 0x8000, .b = 0x8000 }, 0x92, 1 },
+	{ "RGB332/steps-1", argb_u16_to_RGB332,	/* r=1, g=0, b=0 */
+	  { .a = 0xffff, .r = 4682, .g = 4681, .b = 10922 }, 0x20, 1 },
+	{ "RGB332/steps-2", argb_u16_to_RGB332,	/* r=0, g=1, b=1 */
+	  { .a = 0xffff, .r = 4681, .g = 4682, .b = 10923 }, 0x05, 1 },
+	{ "RGB332/round-trip", argb_u16_to_RGB332,	/* r=4, g=5, b=2 */
+	  { .a = 0xffff, .r = 37449, .g = 46811, .b = 43690 }, 0x96, 1 },
+	{ "RGB332/distinct", argb_u16_to_RGB332,	/* r=7, g=4, b=0 */
+	  { .a = 0xffff, .r = 0xffff, .g = 0x8000, .b = 0 }, 0xf0, 1 },
+	{ "BGR233/zero", argb_u16_to_BGR233,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0 }, 0x00, 1 },
+	{ "BGR233/max", argb_u16_to_BGR233,
+	  { .a = 0xffff, .r = 0xffff, .g = 0xffff, .b = 0xffff }, 0xff, 1 },
+	{ "BGR233/red-only", argb_u16_to_BGR233,
+	  { .a = 0xffff, .r = 0xffff, .g = 0, .b = 0 }, 0x07, 1 },
+	{ "BGR233/green-only", argb_u16_to_BGR233,
+	  { .a = 0xffff, .r = 0, .g = 0xffff, .b = 0 }, 0x38, 1 },
+	{ "BGR233/blue-only", argb_u16_to_BGR233,
+	  { .a = 0xffff, .r = 0, .g = 0, .b = 0xffff }, 0xc0, 1 },
+	{ "BGR233/midpoint", argb_u16_to_BGR233,	/* r=4, g=4, b=2 */
+	  { .a = 0xffff, .r = 0x8000, .g = 0x8000, .b = 0x8000 }, 0xa4, 1 },
+	{ "BGR233/steps-1", argb_u16_to_BGR233,	/* r=1, g=0, b=0 */
+	  { .a = 0xffff, .r = 4682, .g = 4681, .b = 10922 }, 0x01, 1 },
+	{ "BGR233/steps-2", argb_u16_to_BGR233,	/* r=0, g=1, b=1 */
+	  { .a = 0xffff, .r = 4681, .g = 4682, .b = 10923 }, 0x48, 1 },
+	{ "BGR233/round-trip", argb_u16_to_BGR233,	/* r=4, g=5, b=2 */
+	  { .a = 0xffff, .r = 37449, .g = 46811, .b = 43690 }, 0xac, 1 },
+	{ "BGR233/distinct", argb_u16_to_BGR233,	/* r=7, g=4, b=0 */
+	  { .a = 0xffff, .r = 0xffff, .g = 0x8000, .b = 0 }, 0x27, 1 },
+};
+
+KUNIT_ARRAY_PARAM_DESC(packed_write, packed_write_cases, name);
+
+static void vkms_format_test_argb_u16_to_packed(struct kunit *test)
+{
+	const struct packed_write_case *c = test->param_value;
+	__le16 expected = cpu_to_le16(c->expected);
+	u16 out[1] = {};
+
+	c->write((u8 *)out, &c->in);
+
+	KUNIT_EXPECT_MEMEQ(test, out, &expected, c->width);
+}
+
 static struct kunit_case vkms_format_test_cases[] = {
 	KUNIT_CASE_PARAM(vkms_format_test_yuv_u16_to_argb_u16, yuv_u16_to_argb_u16_gen_params),
+	KUNIT_CASE_PARAM(vkms_format_test_argb_u16_to_packed, packed_write_gen_params),
 	{}
 };
 
diff --git a/drivers/gpu/drm/vkms/vkms_formats.c b/drivers/gpu/drm/vkms/vkms_formats.c
index 9baf88d209b2..79e99c330533 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.c
+++ b/drivers/gpu/drm/vkms/vkms_formats.c
@@ -693,7 +693,7 @@ static void argb_u16_to_channels(u16 *out_r, u16 *out_g, u16 *out_b, u16 *out_a,
 		*out_a = u16_to_channel(a_size, in_pixel->a);
 }
 
-static void argb_u16_to_RGB565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
+VISIBLE_IF_KUNIT void argb_u16_to_RGB565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
 {
 	__le16 *pixel = (__le16 *)out_pixel;
 	u16 r, g, b;
@@ -702,8 +702,9 @@ static void argb_u16_to_RGB565(u8 *out_pixel, const struct pixel_argb_u16 *in_pi
 
 	*pixel = cpu_to_le16(r << 11 | g << 5 | b);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_to_RGB565);
 
-static void argb_u16_to_BGR565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
+VISIBLE_IF_KUNIT void argb_u16_to_BGR565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
 {
 	__le16 *pixel = (__le16 *)out_pixel;
 	u16 r, g, b;
@@ -712,8 +713,9 @@ static void argb_u16_to_BGR565(u8 *out_pixel, const struct pixel_argb_u16 *in_pi
 
 	*pixel = cpu_to_le16(b << 11 | g << 5 | r);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_to_BGR565);
 
-static void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
+VISIBLE_IF_KUNIT void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
 {
 	u16 r, g, b;
 
@@ -721,8 +723,9 @@ static void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pi
 
 	*out_pixel = r << 5 | g << 2 | b;
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_to_RGB332);
 
-static void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
+VISIBLE_IF_KUNIT void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel)
 {
 	u16 r, g, b;
 
@@ -730,6 +733,7 @@ static void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pi
 
 	*out_pixel = b << 6 | g << 3 | r;
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_to_BGR233);
 
 /**
  * vkms_writeback_row() - Generic loop for all supported writeback format. It is executed just
diff --git a/drivers/gpu/drm/vkms/vkms_formats.h b/drivers/gpu/drm/vkms/vkms_formats.h
index d969cc669a5e..dda4604c95b5 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.h
+++ b/drivers/gpu/drm/vkms/vkms_formats.h
@@ -16,6 +16,10 @@ void get_conversion_matrix_to_argb_u16(u32 format, enum drm_color_encoding encod
 #if IS_ENABLED(CONFIG_KUNIT)
 struct pixel_argb_u16 argb_u16_from_yuv161616(const struct conversion_matrix *matrix,
 					      u16 y, u16 channel_1, u16 channel_2);
+void argb_u16_to_RGB565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
+void argb_u16_to_BGR565(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
+void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
+void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
 #endif
 
 #endif /* _VKMS_FORMATS_H_ */

-- 
2.53.0

