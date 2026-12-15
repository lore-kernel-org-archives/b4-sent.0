From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:29 +0100
Subject: [PATCH v2 06/18] expo: Allow a text object to have its own colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-6-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=4118;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=qHPw+d3tVskX11CM+5gBwBSHSdN/KiuAWWu25DIN6Ok=;
 b=ey6BxnA/IUUwmsogywUNhwBVu+3L22rfyG8IQL0sbCnE+ftDnrkpii7H1MMVKyekdKfR2ptax
 DDzhn6OGFjiBNif5lzRayb8409/bKDqWu/ESermWfh2KQG4+ZlUanlU
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add scene_txt_set_colour() to draw a text object in a chosen foreground
colour, on the normal background.

The colour is applied with vidconsole_push_colour(), keeping the
background as it was. While the object is highlighted it keeps the
reverse-video bar.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 boot/scene.c   | 21 ++++++++++++++++++++-
 include/expo.h | 28 ++++++++++++++++++++++++++++
 2 files changed, 48 insertions(+), 1 deletion(-)

diff --git a/boot/scene.c b/boot/scene.c
index fa8f540bfb0..9babd765b9f 100644
--- a/boot/scene.c
+++ b/boot/scene.c
@@ -245,6 +245,19 @@ int scene_txt_set_font(struct scene *scn, uint id, const char *font_name,
 	return 0;
 }
 
+int scene_txt_set_colour(struct scene *scn, uint id, enum colour_idx colour)
+{
+	struct scene_obj_txt *txt;
+
+	txt = scene_obj_find(scn, id, SCENEOBJT_TEXT);
+	if (!txt)
+		return log_msg_ret("find", -ENOENT);
+	txt->gen.colour_type = SCENECOL_INDEX;
+	txt->gen.colour = colour;
+
+	return 0;
+}
+
 int scene_obj_set_pos(struct scene *scn, uint id, int x, int y)
 {
 	struct scene_obj *obj;
@@ -526,6 +539,7 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 	enum colour_idx fore, back;
 	struct scene_obj_dims dims;
 	struct scene_obj_bbox bbox;
+	bool tinted = false;
 	const char *str;
 	int ret;
 
@@ -561,6 +575,11 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 		video_fill_part(dev, x - inset, y,
 				obj->bbox.x1, obj->bbox.y1,
 				vid_priv->colour_bg);
+	} else if (gen->colour_type != SCENECOL_NONE) {
+		tinted = true;
+		vidconsole_push_colour(cons, gen->colour, back, &old);
+		/* only the foreground is changed */
+		vid_priv->colour_bg = old.colour_bg;
 	}
 
 	mline = alist_get(&gen->lines, 0, typeof(*mline));
@@ -592,7 +611,7 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 		vidconsole_set_cursor_pos(cons, x, y);
 		vidconsole_put_stringn(cons, str + mline->start, mline->len);
 	}
-	if (obj->flags & SCENEOF_POINT)
+	if ((obj->flags & SCENEOF_POINT) || tinted)
 		vidconsole_pop_colour(cons, &old);
 
 	return 0;
diff --git a/include/expo.h b/include/expo.h
index 46eb6b8e833..4d5d8b2a4cc 100644
--- a/include/expo.h
+++ b/include/expo.h
@@ -12,6 +12,7 @@
 #include <dm/ofnode_decl.h>
 #include <linux/bitops.h>
 #include <linux/list.h>
+#include <video.h>
 
 struct udevice;
 
@@ -346,12 +347,25 @@ struct scene_obj_img {
 	char *data;
 };
 
+/**
+ * enum scene_colour_t - how an object's colour is specified
+ *
+ * @SCENECOL_NONE: Use the default colour
+ * @SCENECOL_INDEX: Use a console colour, enum colour_idx
+ */
+enum scene_colour_t {
+	SCENECOL_NONE,
+	SCENECOL_INDEX,
+};
+
 /**
  * struct scene_txt_generic - Generic information common to text objects
  *
  * @str_id: ID of the text string to display
  * @font_name: Name of font (allocated by caller)
  * @font_size: Nominal size of font in pixels
+ * @colour_type: How @colour is to be interpreted, SCENECOL_NONE for default
+ * @colour: Foreground colour to use, depending on @colour_type
  * @lines: alist of struct vidconsole_mline with a separate record for each
  *	line of text
  */
@@ -359,6 +373,8 @@ struct scene_txt_generic {
 	uint str_id;
 	const char *font_name;
 	uint font_size;
+	enum scene_colour_t colour_type;
+	uint colour;
 	struct alist lines;
 };
 
@@ -805,6 +821,18 @@ int scene_txt_set_font(struct scene *scn, uint id, const char *font_name,
 int scene_txted_set_font(struct scene *scn, uint id, const char *font_name,
 			 uint font_size);
 
+/**
+ * scene_txt_set_colour() - Set the foreground colour of a text object
+ *
+ * The colour is ignored while the object is highlighted.
+ *
+ * @scn: Scene to update
+ * @id: ID of text object to update
+ * @colour: Foreground colour to use
+ * Return: 0 if OK, -ENOENT if @id is not a text object
+ */
+int scene_txt_set_colour(struct scene *scn, uint id, enum colour_idx colour);
+
 /**
  * scene_obj_set_pos() - Set the postion of an object
  *

-- 
2.56.1

