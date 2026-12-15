From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:39 +0100
Subject: [PATCH v2 16/18] expo: Take the display rotation into account when
 drawing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-16-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3913;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=5fyvcOlpRek5CDpzTrZwHHospegSbmKhp3TucW6/FQU=;
 b=M3WSP3i/3/noSJGv/MejykeoGYac9VIdtEDeHybSVe7/59BIc5NPiFjKPEv2R5gB/Y/qtJOug
 jMCLB+zUwqxAHykgJlExfyJYvtOSGqzKy4bEOrGV9TS51LnbDdVWmM0
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Text drawn through the console is rotated by the console driver so on a
display which is mounted sideways (a landscape panel used as a
portrait) screen with 'rot' set renders text the right way.

The boxes and the highlight bars of a scene are drawn straight into
the frame buffer though so they stay unrotated.

Convert these rectangles to frame-buffer coordinates in the same way as
the console does it.

Images are not rotated as the bitmap code does not support it.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 boot/scene.c | 65 ++++++++++++++++++++++++++++++++++++++++++++++++++++++------
 1 file changed, 59 insertions(+), 6 deletions(-)

diff --git a/boot/scene.c b/boot/scene.c
index 08ba57ffd6a..9bc690e1423 100644
--- a/boot/scene.c
+++ b/boot/scene.c
@@ -504,6 +504,53 @@ int scene_obj_get_hw(struct scene *scn, uint id, int *widthp)
 	return 0;
 }
 
+static void scene_rot_rect(const struct video_priv *priv, int *x0, int *y0,
+			   int *x1, int *y1)
+{
+	const int w = priv->xsize;
+	const int h = priv->ysize;
+	const int cx0 = *x0, cy0 = *y0, cx1 = *x1, cy1 = *y1;
+
+	switch (priv->rot % 4) {
+	case 1:
+		*x0 = w - cy1;
+		*x1 = w - cy0;
+		*y0 = cx0;
+		*y1 = cx1;
+		break;
+	case 2:
+		*x0 = w - cx1;
+		*x1 = w - cx0;
+		*y0 = h - cy1;
+		*y1 = h - cy0;
+		break;
+	case 3:
+		*x0 = cy0;
+		*x1 = cy1;
+		*y0 = h - cx1;
+		*y1 = h - cx0;
+		break;
+	}
+}
+
+/** scene_fill_part() - video_fill_part() for console coordinates */
+static int scene_fill_part(struct udevice *dev, int x0, int y0, int x1, int y1,
+			   u32 colour)
+{
+	scene_rot_rect(dev_get_uclass_priv(dev), &x0, &y0, &x1, &y1);
+
+	return video_fill_part(dev, x0, y0, x1, y1, colour);
+}
+
+/** scene_draw_box() - video_draw_box() for console coordinates */
+static int scene_draw_box(struct udevice *dev, int x0, int y0, int x1, int y1,
+			  int width, u32 colour)
+{
+	scene_rot_rect(dev_get_uclass_priv(dev), &x0, &y0, &x1, &y1);
+
+	return video_draw_box(dev, x0, y0, x1, y1, width, colour);
+}
+
 /**
  * scene_render_background() - Render the background for an object
  *
@@ -544,12 +591,12 @@ static void scene_render_background(struct scene_obj *obj, bool box_only,
 		return;
 
 	vidconsole_push_colour(cons, fore, back, &old);
-	video_fill_part(dev, sel->x0 - inset, sel->y0 - inset,
+	scene_fill_part(dev, sel->x0 - inset, sel->y0 - inset,
 			sel->x1 + inset, sel->y1 + inset,
 			vid_priv->colour_fg);
 	vidconsole_pop_colour(cons, &old);
 	if (box_only) {
-		video_fill_part(dev, sel->x0, sel->y0, sel->x1, sel->y1,
+		scene_fill_part(dev, sel->x0, sel->y0, sel->x1, sel->y1,
 				vid_priv->colour_bg);
 	}
 }
@@ -604,7 +651,7 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 			vid_priv->colour_bg = video_rgb_to_colour(vid_priv,
 								  exp->hl_bg_rgb);
 		}
-		video_fill_part(dev, x - inset, y,
+		scene_fill_part(dev, x - inset, y,
 				obj->bbox.x1, obj->bbox.y1,
 				vid_priv->colour_bg);
 	} else if (gen->colour_type != SCENECOL_NONE) {
@@ -736,7 +783,7 @@ static int scene_obj_render(struct scene_obj *obj, bool text_mode)
 
 		if (box->has_rgb)
 			colour = video_rgb_to_colour(vid_priv, box->rgb);
-		video_draw_box(dev, obj->bbox.x0, obj->bbox.y0, obj->bbox.x1,
+		scene_draw_box(dev, obj->bbox.x0, obj->bbox.y0, obj->bbox.x1,
 			       obj->bbox.y1, box->width, colour);
 		break;
 	}
@@ -809,8 +856,14 @@ int scene_arrange(struct scene *scn)
 	if (dev) {
 		struct video_priv *priv = dev_get_uclass_priv(dev);
 
-		xsize = priv->xsize;
-		ysize = priv->ysize;
+		/* the layout is in the coordinates of the rotated console */
+		if (priv->rot % 2) {
+			xsize = priv->ysize;
+			ysize = priv->xsize;
+		} else {
+			xsize = priv->xsize;
+			ysize = priv->ysize;
+		}
 	}
 
 	ret = scene_calc_arrange(scn, &arr);

-- 
2.56.1

