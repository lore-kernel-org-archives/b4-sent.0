From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:28 +0100
Subject: [PATCH v2 05/18] video: Add video_rgb_to_colour()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-5-1e92e78a87d6@protonmail.com>
References: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
In-Reply-To: <20261215-b4-expo-colours-v2-0-1e92e78a87d6@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Simon Glass <sjg@chromium.org>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Alexander Martinz <amartinz@shiftphones.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3530;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=3dTa1jyjZuFrOlvykWEXZQaKjIkGngi1jquuVGqB0GU=;
 b=+LJf7E9mI7vXFsk05TE7FOl+KQ3WSE6kLJDwYTTbCI88lTQU47VOI4SWkUiES0V+qfAqWbzob
 Na39OKmadvrCUJCuZ0iVc2yNE8bvyN6zmwwpqCfT3LsOAvPLIpLyFeZ
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

video_index_to_colour() can only produce the sixteen console colours.
Split its pixel format conversion out into video_rgb_to_colour() so that
code which wants an arbitrary colour can get a value matching the
framebuffer format. The colour is passed as 0xRRGGBB, which avoids narrow
arguments and is the form expo uses.

Make video_index_to_colour() call it.

For an unknown pixel format only black and white are supported.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/video/video-uclass.c | 32 ++++++++++++++++++--------------
 include/video.h              | 10 ++++++++++
 2 files changed, 28 insertions(+), 14 deletions(-)

diff --git a/drivers/video/video-uclass.c b/drivers/video/video-uclass.c
index 22183d00d97..9eb8e3dcc59 100644
--- a/drivers/video/video-uclass.c
+++ b/drivers/video/video-uclass.c
@@ -333,31 +333,29 @@ static const struct vid_rgb colours[VID_COLOUR_COUNT] = {
 	{ 0x40, 0x40, 0x40 },  /* dark gray */
 };
 
-u32 video_index_to_colour(struct video_priv *priv, enum colour_idx idx)
+u32 video_rgb_to_colour(struct video_priv *priv, u32 rgb)
 {
+	const uint r = (rgb >> 16) & 0xff;
+	const uint g = (rgb >> 8) & 0xff;
+	const uint b = rgb & 0xff;
+
 	switch (priv->bpix) {
 	case VIDEO_BPP16:
 		if (CONFIG_IS_ENABLED(VIDEO_BPP16)) {
-			return ((colours[idx].r >> 3) << 11) |
-			       ((colours[idx].g >> 2) <<  5) |
-			       ((colours[idx].b >> 3) <<  0);
+			return ((r >> 3) << 11) |
+			       ((g >> 2) <<  5) |
+			       ((b >> 3) <<  0);
 		}
 		break;
 	case VIDEO_BPP32:
 		if (CONFIG_IS_ENABLED(VIDEO_BPP32)) {
 			switch (priv->format) {
 			case VIDEO_X2R10G10B10:
-				return (colours[idx].r << 22) |
-				       (colours[idx].g << 12) |
-				       (colours[idx].b <<  2);
+				return (r << 22) | (g << 12) | (b <<  2);
 			case VIDEO_RGBA8888:
-				return (colours[idx].r << 24) |
-				       (colours[idx].g << 16) |
-				       (colours[idx].b << 8) | 0xff;
+				return (r << 24) | (g << 16) | (b << 8) | 0xff;
 			default:
-				return (colours[idx].r << 16) |
-				       (colours[idx].g <<  8) |
-				       (colours[idx].b <<  0);
+				return (r << 16) | (g <<  8) | (b <<  0);
 			}
 		}
 		break;
@@ -369,12 +367,18 @@ u32 video_index_to_colour(struct video_priv *priv, enum colour_idx idx)
 	 * For unknown bit arrangements just support
 	 * black and white.
 	 */
-	if (idx)
+	if (rgb)
 		return 0xffffff; /* white */
 
 	return 0x000000; /* black */
 }
 
+u32 video_index_to_colour(struct video_priv *priv, enum colour_idx idx)
+{
+	return video_rgb_to_colour(priv, (colours[idx].r << 16) |
+				   (colours[idx].g << 8) | colours[idx].b);
+}
+
 void video_set_default_colors(struct udevice *dev, bool invert)
 {
 	struct video_priv *priv = dev_get_uclass_priv(dev);
diff --git a/include/video.h b/include/video.h
index 8e4c1544e56..27448a45cf4 100644
--- a/include/video.h
+++ b/include/video.h
@@ -211,6 +211,16 @@ enum colour_idx {
  */
 u32 video_index_to_colour(struct video_priv *priv, enum colour_idx idx);
 
+/**
+ * video_rgb_to_colour() - convert an RGB value to a pixel's internal format
+ *
+ * @priv	private data of the video device (UCLASS_VIDEO)
+ * @rgb		colour as 0xRRGGBB
+ * Return:	colour value, suitable for @priv->colour_fg / @priv->colour_bg
+ *		or video_fill()
+ */
+u32 video_rgb_to_colour(struct video_priv *priv, u32 rgb);
+
 /**
  * video_reserve() - Reserve frame-buffer memory for video devices
  *

-- 
2.56.1

