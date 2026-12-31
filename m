From: Sidharth Saha <ssaha2000@gmail.com>
Date: Wed, 30 Dec 2026 22:33:01 -0700
Subject: [PATCH v4 3/3] drm/vkms: Add KUnit tests for RGB565 and BGR565
 read conversions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-rgb565-test-v4-3-df36eee3529b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798695183; l=5405;
 i=ssaha2000@gmail.com; s=20261116; h=from:subject:message-id;
 bh=lu9qCBaC0+JFIGRLFa+JFVpwP/3xyCnpsJlEMejchHY=;
 b=WuMHycXPKzy6yGa+xSXrlNfYGFjP5w7GOcDS+VtGpQrXB32ghIHKtVTiP+E7BAuAz2V3ej8/j
 AVPw33DFC4PCQkWgXN1QWGcoCY/YTgjjPocr31eXWI7I+56j9PzTkc5
X-Developer-Key: i=ssaha2000@gmail.com; a=ed25519;
 pk=wMWW9xOklVZkO7Yh4yIXvhVVRs/3ROsqgjTt8XBGybI=
X-Endpoint-Received: by B4 Relay for ssaha2000@gmail.com/20261116 with auth_id=1541
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

argb_u16_from_RGB565() and argb_u16_from_BGR565() now use the
channels_to_argb_u16() helper added in commit 3d50b0358bb1 ("drm/vkms:
add a helper for channel to argb_u16 conversion"). Test them against
hand-computed values, using the same table-driven layout.

Make both functions visible to KUnit.

Reviewed-by: Louis Chauvet <louis.chauvet@bootlin.com>
Acked-by: Oarora Etimis <oaroraetimis@gmail.com>
Signed-off-by: Sidharth Saha <ssaha2000@gmail.com>
---
 drivers/gpu/drm/vkms/tests/vkms_format_test.c | 41 +++++++++++++++++++++++++++
 drivers/gpu/drm/vkms/vkms_formats.c           |  6 ++--
 drivers/gpu/drm/vkms/vkms_formats.h           |  2 ++
 3 files changed, 47 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/vkms/tests/vkms_format_test.c b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
index 674e9406d699..3cb92e4c9235 100644
--- a/drivers/gpu/drm/vkms/tests/vkms_format_test.c
+++ b/drivers/gpu/drm/vkms/tests/vkms_format_test.c
@@ -392,10 +392,51 @@ static void vkms_format_test_argb_u16_from_u8(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, out.a, 0xffff);
 }
 
+struct u16_565_read_case {
+	const char *name;
+	struct pixel_argb_u16 (*read)(const __le16 *pixel);
+	u16 in;
+	u16 r, g, b;
+};
+
+static const struct u16_565_read_case u16_565_read_cases[] = {
+	{ "RGB565/zero",       argb_u16_from_RGB565, 0x0000,     0,     0,     0 },
+	{ "RGB565/max",        argb_u16_from_RGB565, 0xffff, 65535, 65535, 65535 },
+	{ "RGB565/red-only",   argb_u16_from_RGB565, 0xf800, 65535,     0,     0 },
+	{ "RGB565/green-only", argb_u16_from_RGB565, 0x07e0,     0, 65535,     0 },
+	{ "RGB565/blue-only",  argb_u16_from_RGB565, 0x001f,     0,     0, 65535 },
+	{ "RGB565/low",        argb_u16_from_RGB565, 0x0821,  2114,  1040,  2114 }, /* 1,1,1 */
+	{ "RGB565/mid",        argb_u16_from_RGB565, 0x8410, 33825, 33288, 33825 }, /* 16,32,16 */
+	{ "RGB565/distinct",   argb_u16_from_RGB565, 0xfc00, 65535, 33288,     0 }, /* 31,32,0 */
+	{ "BGR565/zero",       argb_u16_from_BGR565, 0x0000,     0,     0,     0 },
+	{ "BGR565/max",        argb_u16_from_BGR565, 0xffff, 65535, 65535, 65535 },
+	{ "BGR565/red-only",   argb_u16_from_BGR565, 0x001f, 65535,     0,     0 },
+	{ "BGR565/green-only", argb_u16_from_BGR565, 0x07e0,     0, 65535,     0 },
+	{ "BGR565/blue-only",  argb_u16_from_BGR565, 0xf800,     0,     0, 65535 },
+	{ "BGR565/low",        argb_u16_from_BGR565, 0x0821,  2114,  1040,  2114 }, /* 1,1,1 */
+	{ "BGR565/mid",        argb_u16_from_BGR565, 0x8410, 33825, 33288, 33825 }, /* 16,32,16 */
+	{ "BGR565/distinct",   argb_u16_from_BGR565, 0x041f, 65535, 33288,     0 }, /* 31,32,0 */
+};
+
+KUNIT_ARRAY_PARAM_DESC(u16_565_read, u16_565_read_cases, name);
+
+static void vkms_format_test_argb_u16_from_le16(struct kunit *test)
+{
+	const struct u16_565_read_case *c = test->param_value;
+	__le16 px = cpu_to_le16(c->in);
+	struct pixel_argb_u16 out = c->read(&px);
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
 	KUNIT_CASE_PARAM(vkms_format_test_argb_u16_from_u8, u8_read_gen_params),
+	KUNIT_CASE_PARAM(vkms_format_test_argb_u16_from_le16, u16_565_read_gen_params),
 	{}
 };
 
diff --git a/drivers/gpu/drm/vkms/vkms_formats.c b/drivers/gpu/drm/vkms/vkms_formats.c
index ed76d926bb88..6adff4b87b26 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.c
+++ b/drivers/gpu/drm/vkms/vkms_formats.c
@@ -251,21 +251,23 @@ static struct pixel_argb_u16 channels_to_argb_u16(u16 in_r, u16 in_g, u16 in_b,
 	return out_pixel;
 }
 
-static struct pixel_argb_u16 argb_u16_from_RGB565(const __le16 *pixel)
+VISIBLE_IF_KUNIT struct pixel_argb_u16 argb_u16_from_RGB565(const __le16 *pixel)
 {
 	u16 rgb_565 = le16_to_cpu(*pixel);
 
 	return channels_to_argb_u16((rgb_565 >> 11) & 0x1f, (rgb_565 >> 5) & 0x3f,
 				    rgb_565 & 0x1f, 0xffff, 5, 6, 5, 0);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_from_RGB565);
 
-static struct pixel_argb_u16 argb_u16_from_BGR565(const __le16 *pixel)
+VISIBLE_IF_KUNIT struct pixel_argb_u16 argb_u16_from_BGR565(const __le16 *pixel)
 {
 	u16 bgr_565 = le16_to_cpu(*pixel);
 
 	return channels_to_argb_u16(bgr_565 & 0x1f, (bgr_565 >> 5) & 0x3f,
 				    (bgr_565 >> 11) & 0x1f, 0xffff, 5, 6, 5, 0);
 }
+EXPORT_SYMBOL_IF_KUNIT(argb_u16_from_BGR565);
 
 VISIBLE_IF_KUNIT struct pixel_argb_u16 argb_u16_from_RGB332(u8 pixel)
 {
diff --git a/drivers/gpu/drm/vkms/vkms_formats.h b/drivers/gpu/drm/vkms/vkms_formats.h
index 368b778592d4..32d6f8f12bf5 100644
--- a/drivers/gpu/drm/vkms/vkms_formats.h
+++ b/drivers/gpu/drm/vkms/vkms_formats.h
@@ -22,6 +22,8 @@ struct pixel_argb_u16 argb_u16_from_RGB332(u8 pixel);
 struct pixel_argb_u16 argb_u16_from_BGR233(u8 pixel);
 void argb_u16_to_RGB332(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
 void argb_u16_to_BGR233(u8 *out_pixel, const struct pixel_argb_u16 *in_pixel);
+struct pixel_argb_u16 argb_u16_from_RGB565(const __le16 *pixel);
+struct pixel_argb_u16 argb_u16_from_BGR565(const __le16 *pixel);
 #endif
 
 #endif /* _VKMS_FORMATS_H_ */

-- 
2.53.0

