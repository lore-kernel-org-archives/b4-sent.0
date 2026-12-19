From: Petr Hodina <petr.hodina@protonmail.com>
Date: Sat, 19 Dec 2026 13:49:05 +0100
Subject: [PATCH v2 1/4] video: truetype: ignore the alpha byte of 32-bit
 colours
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-simplefb-a8r8g8b8-v2-1-6d209b8ae432@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797684561; l=3141;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=2S9bSr3bC9DUay5+wO7/0XTOEr50xbKHRoK4IUSheMw=;
 b=FhZ6/sG+Q/p8LjYNeTEIxFxAvxYOSBYt4gEe2WPYfGKiE0MAGIaE1haaep/Rrfw43onryQyXp
 XPu4ZQvQXD2BhcysoxsL51WFd0ZtNmkrX00q5B4/hllXx2ZRy+v7C3b
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TrueType console treats any non-zero colour as not black.

Ignore the alpha byte when checking the colour and keep it when drawing
dark text.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/video/console_truetype.c | 32 ++++++++++++++++++++++++++------
 1 file changed, 26 insertions(+), 6 deletions(-)

diff --git a/drivers/video/console_truetype.c b/drivers/video/console_truetype.c
index b9b6f394fbc..9614a373844 100644
--- a/drivers/video/console_truetype.c
+++ b/drivers/video/console_truetype.c
@@ -270,6 +270,24 @@ static int console_truetype_move_rows(struct udevice *dev, uint rowdst,
 	return 0;
 }
 
+/* Get the alpha byte of a 32-bit pixel or 0 if the format has none */
+static u32 alpha_mask(struct video_priv *priv)
+{
+	if (priv->format == VIDEO_RGBA8888 || priv->format == VIDEO_X2R10G10B10)
+		return 0;
+
+	return 0xff000000;
+}
+
+/* Check for a colour other than black ignoring any alpha byte */
+static bool colour_is_set(struct video_priv *priv, u32 colour)
+{
+	if (priv->bpix == VIDEO_BPP32)
+		colour &= ~alpha_mask(priv);
+
+	return colour;
+}
+
 static int console_truetype_putc_xy(struct udevice *dev, uint x, uint y,
 				    int cp)
 {
@@ -397,6 +415,7 @@ static int console_truetype_putc_xy(struct udevice *dev, uint x, uint y,
 		}
 		case VIDEO_BPP32: {
 			u32 *dst = (u32 *)line + xoff;
+			u32 alpha = alpha_mask(vid_priv);
 			int i;
 
 			if (IS_ENABLED(CONFIG_VIDEO_BPP32)) {
@@ -404,16 +423,16 @@ static int console_truetype_putc_xy(struct udevice *dev, uint x, uint y,
 					int val = *bits;
 					int out;
 
-					if (vid_priv->colour_bg)
+					if (colour_is_set(vid_priv, vid_priv->colour_bg))
 						val = 255 - val;
 					if (vid_priv->format == VIDEO_X2R10G10B10)
 						out = val << 2 | val << 12 | val << 22;
 					else
 						out = val | val << 8 | val << 16;
-					if (vid_priv->colour_fg)
+					if (colour_is_set(vid_priv, vid_priv->colour_fg))
 						*dst++ |= out;
 					else
-						*dst++ &= out;
+						*dst++ &= out | alpha;
 					bits++;
 				}
 				end = dst;
@@ -953,7 +972,7 @@ static int truetype_set_cursor_visible(struct udevice *dev, bool visible,
 	height = met->font_size;
 	xoff = 0;
 
-	val = vid_priv->colour_bg ? 0 : 255;
+	val = colour_is_set(vid_priv, vid_priv->colour_bg) ? 0 : 255;
 	width = VIDCONSOLE_CURSOR_WIDTH;
 
 	/* Figure out where to write the cursor in the frame buffer */
@@ -997,6 +1016,7 @@ static int truetype_set_cursor_visible(struct udevice *dev, bool visible,
 		}
 		case VIDEO_BPP32: {
 			u32 *dst = (u32 *)line + xoff;
+			u32 alpha = alpha_mask(vid_priv);
 			int i;
 
 			if (IS_ENABLED(CONFIG_VIDEO_BPP32)) {
@@ -1007,10 +1027,10 @@ static int truetype_set_cursor_visible(struct udevice *dev, bool visible,
 						out = val << 2 | val << 12 | val << 22;
 					else
 						out = val | val << 8 | val << 16;
-					if (vid_priv->colour_fg)
+					if (colour_is_set(vid_priv, vid_priv->colour_fg))
 						*dst++ |= out;
 					else
-						*dst++ &= out;
+						*dst++ &= out | alpha;
 				}
 			}
 			break;

-- 
2.56.1

