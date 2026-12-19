From: Petr Hodina <petr.hodina@protonmail.com>
Date: Sat, 19 Dec 2026 13:49:07 +0100
Subject: [PATCH v2 3/4] test: dm: video: check the alpha byte of bitmaps
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-simplefb-a8r8g8b8-v2-3-6d209b8ae432@protonmail.com>
References: <20261219-b4-simplefb-a8r8g8b8-v2-0-6d209b8ae432@protonmail.com>
In-Reply-To: <20261219-b4-simplefb-a8r8g8b8-v2-0-6d209b8ae432@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Tom Rini <trini@konsulko.com>, 
 Igor Belwon <igor.belwon@mentallysanemainliners.org>, 
 Aelin Reidel <aelin@mainlining.org>, Luca Weiss <luca.weiss@fairphone.com>, 
 Simon Glass <sjg@chromium.org>, Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Quentin Schulz <quentin.schulz@cherry.de>, David Heidelberg <david@ixit.cz>, 
 Petr Pavlata <petr@acrux.cz>, Petr Hodina <petr.hodina@protonmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Julien Stephan <jstephan@baylibre.com>, Johan Jonker <jbx6244@gmail.com>, 
 Shahriyar Jalayeri <shahriyar@byteray.co.uk>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Daniel Golle <daniel@makrotopia.org>, 
 Casey Connolly <casey.connolly@linaro.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797684561; l=4838;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=6YIuS4OwT4pa67bXcV/rg0OGtJ/nU8EG3dtRB0rRRYw=;
 b=EWiYrXjAGeDfQ2ZvBXERL5dmRWzLtGof5SlT3iURaOyk1q0kAyCcLrClU0gRlQNHcfkKwwf1X
 gXB6fJgzPGMDx9o5QOCxAFHnYV8wqvH9kWf7oA6MnerttVydcNpv3Wh
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The existing bitmap tests only compare the size of the compressed
framebuffer and none of them draws a 32bpp bitmap.

Draw 8, 24 and 32bpp bitmaps on a 32bpp display and check the value of
each pixel, including the alpha byte.

Enable CONFIG_BMP_32BPP on sandbox so the 32bpp path is built.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 configs/sandbox_defconfig |   1 +
 test/dm/video.c           | 119 ++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 120 insertions(+)

diff --git a/configs/sandbox_defconfig b/configs/sandbox_defconfig
index 626daa3f624..ccd29077be5 100644
--- a/configs/sandbox_defconfig
+++ b/configs/sandbox_defconfig
@@ -387,6 +387,7 @@ CONFIG_OSD=y
 CONFIG_SANDBOX_OSD=y
 CONFIG_BMP_16BPP=y
 CONFIG_BMP_24BPP=y
+CONFIG_BMP_32BPP=y
 CONFIG_W1=y
 CONFIG_W1_GPIO=y
 CONFIG_W1_EEPROM=y
diff --git a/test/dm/video.c b/test/dm/video.c
index d657a661f23..50412425d08 100644
--- a/test/dm/video.c
+++ b/test/dm/video.c
@@ -580,6 +580,125 @@ static int dm_test_video_bmp32(struct unit_test_state *uts)
 }
 DM_TEST(dm_test_video_bmp32, UTF_SCAN_PDATA | UTF_SCAN_FDT);
 
+#define ALPHA	((u32)CONFIG_VIDEO_ALPHA << 24)
+
+/* A 4x1 bitmap, where only an 8bpp one has a palette of one colour */
+#define BMP_COLOURS(bits)	((bits) == 8 ? 1 : 0)
+#define BMP_OFFSET(bits)	(54 + 4 * BMP_COLOURS(bits))
+#define BMP_DATA(bits)		(4 * (bits) / 8)
+#define BMP_SIZE(bits)		(BMP_OFFSET(bits) + BMP_DATA(bits))
+
+#define BMP_HEADER(bits)						\
+	'B', 'M',			/* signature */			\
+	BMP_SIZE(bits), 0, 0, 0,	/* file size */			\
+	0, 0, 0, 0,			/* reserved */			\
+	BMP_OFFSET(bits), 0, 0, 0,	/* data offset */		\
+	40, 0, 0, 0,			/* info header size */		\
+	4, 0, 0, 0,			/* width */			\
+	1, 0, 0, 0,			/* height */			\
+	1, 0,				/* planes */			\
+	(bits), 0,			/* bit count */			\
+	0, 0, 0, 0,			/* compression (BI_RGB) */	\
+	BMP_DATA(bits), 0, 0, 0,	/* image size */		\
+	0, 0, 0, 0,			/* x pixels per m */		\
+	0, 0, 0, 0,			/* y pixels per m */		\
+	BMP_COLOURS(bits), 0, 0, 0,	/* colours used */		\
+	0, 0, 0, 0			/* colours important */
+
+static const u8 alpha_bmp8[] = {
+	BMP_HEADER(8),
+	0x11, 0x22, 0x33, 0x00,		/* palette entry 0 */
+	0x00, 0x00, 0x00, 0x00,		/* pixel data */
+};
+
+static const u8 alpha_bmp24[] = {
+	BMP_HEADER(24),
+	0x11, 0x22, 0x33,		/* pixel 0 */
+	0x11, 0x22, 0x33,		/* pixel 1 */
+	0x11, 0x22, 0x33,		/* pixel 2 */
+	0x11, 0x22, 0x33,		/* pixel 3 */
+};
+
+static const u8 alpha_bmp32[] = {
+	BMP_HEADER(32),
+	0x11, 0x22, 0x33, 0x00,		/* pixel 0 */
+	0x11, 0x22, 0x33, 0x00,		/* pixel 1 */
+	0x11, 0x22, 0x33, 0x80,		/* pixel 2 */
+	0x11, 0x22, 0x33, 0x80,		/* pixel 3 */
+};
+
+/* Draw a bitmap on a 32bpp display and return the framebuffer */
+static int draw_bmp32(struct unit_test_state *uts, const u8 *bmp, int size,
+		      u32 **fbp)
+{
+	struct video_priv *priv;
+	struct udevice *dev;
+
+	ut_assertok(uclass_find_first_device(UCLASS_VIDEO, &dev));
+	ut_assertnonnull(dev);
+	ut_assertok(sandbox_sdl_set_bpp(dev, VIDEO_BPP32));
+	priv = dev_get_uclass_priv(dev);
+
+	memcpy(map_sysmem(0, size), bmp, size);
+	ut_assertok(video_bmp_display(dev, 0, 0, 0, false));
+	*fbp = priv->fb;
+
+	return 0;
+}
+
+/* Test the alpha byte when drawing an 8bpp bitmap */
+static int dm_test_video_bmp_alpha8(struct unit_test_state *uts)
+{
+	u32 *fb;
+	int x;
+
+	ut_assertok(draw_bmp32(uts, alpha_bmp8, sizeof(alpha_bmp8), &fb));
+	for (x = 0; x < 4; x++)
+		ut_asserteq(ALPHA | 0x332211, fb[x]);
+
+	return 0;
+}
+DM_TEST(dm_test_video_bmp_alpha8, UTF_SCAN_PDATA | UTF_SCAN_FDT);
+
+/* Test the alpha byte when drawing a 24bpp bitmap */
+static int dm_test_video_bmp_alpha24(struct unit_test_state *uts)
+{
+	u32 *fb;
+	int x;
+
+	if (!IS_ENABLED(CONFIG_BMP_24BPP))
+		return -EAGAIN;
+
+	ut_assertok(draw_bmp32(uts, alpha_bmp24, sizeof(alpha_bmp24), &fb));
+	for (x = 0; x < 4; x++)
+		ut_asserteq(ALPHA | 0x332211, fb[x]);
+
+	return 0;
+}
+DM_TEST(dm_test_video_bmp_alpha24, UTF_SCAN_PDATA | UTF_SCAN_FDT);
+
+/* Test the alpha byte when drawing a 32bpp bitmap */
+static int dm_test_video_bmp_alpha32(struct unit_test_state *uts)
+{
+	u32 *fb, alpha;
+	int x;
+
+	if (!IS_ENABLED(CONFIG_BMP_32BPP))
+		return -EAGAIN;
+
+	ut_assertok(draw_bmp32(uts, alpha_bmp32, sizeof(alpha_bmp32), &fb));
+	for (x = 0; x < 4; x++) {
+		/* with 0, the alpha of the bitmap is kept */
+		alpha = ALPHA;
+		if (!CONFIG_VIDEO_ALPHA && x >= 2)
+			alpha = 0x80000000;
+		ut_asserteq(alpha | 0x332211, fb[x]);
+	}
+
+	return 0;
+}
+DM_TEST(dm_test_video_bmp_alpha32, UTF_SCAN_PDATA | UTF_SCAN_FDT);
+
 /* Test drawing a compressed bitmap file */
 static int dm_test_video_bmp_comp(struct unit_test_state *uts)
 {

-- 
2.56.1

