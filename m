From: Petr Hodina <petr.hodina@protonmail.com>
Date: Sat, 19 Dec 2026 13:49:06 +0100
Subject: [PATCH v2 2/4] video: make the alpha byte of 32-bit pixels
 configurable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-simplefb-a8r8g8b8-v2-2-6d209b8ae432@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797684561; l=4918;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=XdIKe5YkAIQo2BwoCrXG87QDjB0Hj3ArAYu8JEvSGmw=;
 b=29A1G/5rnJLVMoTl+atChYGoIWB+LRnehkoEcBHxvReD/loqKhGGE/lza6gC8A9kcQNP5A+ow
 q76DuCk21LqDcnfVYCICmJeMcwkLbkPjU/P5Y4UGXJ25ONqXPpd+mD+
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

U-Boot leaves the spare byte of a 32-bit pixel zero. The X formats ignore
it but a simple-framebuffer node with format "a8r8g8b8" blends it as fully
transparent and the screen stays black.

Add CONFIG_VIDEO_ALPHA and write the value to that byte both for console
colours and when drawing bitmaps. It defaults to 0 so that existing boards
are not affected.

Boards which need opaque pixels set it to 0xff.

Sandbox defaults to 0xff. The bitmap tests compare the compressed
framebuffer so clear the alpha byte before compressing it to keep their
sizes independent of the value.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/video/Kconfig        | 12 ++++++++++++
 drivers/video/video-uclass.c |  4 +++-
 drivers/video/video_bmp.c    | 11 ++++++++---
 test/dm/video.c              | 28 +++++++++++++++++++++++-----
 4 files changed, 46 insertions(+), 9 deletions(-)

diff --git a/drivers/video/Kconfig b/drivers/video/Kconfig
index de0197b21cd..7fb3587cd87 100644
--- a/drivers/video/Kconfig
+++ b/drivers/video/Kconfig
@@ -1200,6 +1200,18 @@ config BMP_32BPP
 
 endif # VIDEO
 
+config VIDEO_ALPHA
+	hex "Value of the alpha byte in 32-bit pixels"
+	depends on VIDEO || SPL_VIDEO
+	range 0x0 0xff
+	default 0xff if SANDBOX
+	default 0x0
+	help
+	  Enable this to set the alpha channel value of a 32-bit pixel. The
+	  X formats ignore it. Set it to 0xff if the display hardware treats
+	  the byte as alpha. e.g. with a simple-framebuffer node which has
+	  format "a8r8g8b8".
+
 config SPL_VIDEO
 	bool "Enable driver model support for LCD/video in SPL"
 	depends on SPL_DM
diff --git a/drivers/video/video-uclass.c b/drivers/video/video-uclass.c
index 22183d00d97..8f8be483a65 100644
--- a/drivers/video/video-uclass.c
+++ b/drivers/video/video-uclass.c
@@ -355,7 +355,9 @@ u32 video_index_to_colour(struct video_priv *priv, enum colour_idx idx)
 				       (colours[idx].g << 16) |
 				       (colours[idx].b << 8) | 0xff;
 			default:
-				return (colours[idx].r << 16) |
+				/* the top byte is ignored by the X formats */
+				return ((u32)CONFIG_VIDEO_ALPHA << 24) |
+				       (colours[idx].r << 16) |
 				       (colours[idx].g <<  8) |
 				       (colours[idx].b <<  0);
 			}
diff --git a/drivers/video/video_bmp.c b/drivers/video/video_bmp.c
index c6710f898da..61944ba7611 100644
--- a/drivers/video/video_bmp.c
+++ b/drivers/video/video_bmp.c
@@ -88,7 +88,7 @@ static void write_pix8(u8 *fb, uint bpix, enum video_format eformat,
 			*fb++ = cte->blue;
 			*fb++ = cte->green;
 			*fb++ = cte->red;
-			*fb++ = 0;
+			*fb++ = CONFIG_VIDEO_ALPHA;
 		}
 	}
 }
@@ -423,7 +423,7 @@ int video_bmp_display(struct udevice *dev, ulong bmp_image, int x, int y,
 						*fb++ = *bmap++;
 						*fb++ = *bmap++;
 						*fb++ = *bmap++;
-						*fb++ = 0;
+						*fb++ = CONFIG_VIDEO_ALPHA;
 					}
 				}
 				fb -= priv->line_length + width * (bpix / 8);
@@ -461,7 +461,12 @@ int video_bmp_display(struct udevice *dev, ulong bmp_image, int x, int y,
 						*fb++ = *bmap++;
 						*fb++ = *bmap++;
 						*fb++ = *bmap++;
-						*fb++ = *bmap++;
+						/* 0 keeps the BMP's alpha */
+						if (CONFIG_VIDEO_ALPHA)
+							*fb++ = CONFIG_VIDEO_ALPHA;
+						else
+							*fb++ = *bmap;
+						bmap++;
 					}
 				}
 				fb -= priv->line_length + width * (bpix / 8);
diff --git a/test/dm/video.c b/test/dm/video.c
index cc854d0e042..d657a661f23 100644
--- a/test/dm/video.c
+++ b/test/dm/video.c
@@ -46,12 +46,25 @@ static int dm_test_video_base(struct unit_test_state *uts)
 }
 DM_TEST(dm_test_video_base, UTF_SCAN_PDATA | UTF_SCAN_FDT);
 
+static void clear_alpha(struct video_priv *priv, void *buf)
+{
+	u32 *pix = buf;
+	int i;
+
+	if (priv->bpix != VIDEO_BPP32 || priv->format == VIDEO_RGBA8888 ||
+	    priv->format == VIDEO_X2R10G10B10)
+		return;
+
+	for (i = 0; i < priv->fb_size / sizeof(*pix); i++)
+		pix[i] &= 0x00ffffff;
+}
+
 int video_compress_fb(struct unit_test_state *uts, struct udevice *dev,
 		      bool use_copy)
 {
 	struct video_priv *priv = dev_get_uclass_priv(dev);
 	uint destlen;
-	void *dest;
+	void *dest, *src;
 	int ret;
 
 	if (!IS_ENABLED(CONFIG_VIDEO_COPY))
@@ -59,12 +72,17 @@ int video_compress_fb(struct unit_test_state *uts, struct udevice *dev,
 
 	destlen = priv->fb_size;
 	dest = malloc(priv->fb_size);
-	if (!dest)
+	src = malloc(priv->fb_size);
+	if (!dest || !src) {
+		free(src);
+		free(dest);
 		return -ENOMEM;
-	ret = BZ2_bzBuffToBuffCompress(dest, &destlen,
-				       use_copy ? priv->copy_fb : priv->fb,
-				       priv->fb_size,
+	}
+	memcpy(src, use_copy ? priv->copy_fb : priv->fb, priv->fb_size);
+	clear_alpha(priv, src);
+	ret = BZ2_bzBuffToBuffCompress(dest, &destlen, src, priv->fb_size,
 				       3, 0, 0);
+	free(src);
 	free(dest);
 	if (ret)
 		return ret;

-- 
2.56.1

