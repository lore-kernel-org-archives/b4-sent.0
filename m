From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:31 +0100
Subject: [PATCH v2 08/18] expo: Allow a text object to have an RGB colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-8-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=2994;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=eCtbgBb68vckPEj9j5uSHD/r14Qh5ZSZ3y7aFtlsBFw=;
 b=J1XDe0oG0o2eX2hqUmsFsaPpRK3d5Wtq6hQhmSWDuUChvXAZxUGG9W9bL821AHC1k9yAfTVKe
 H7JKS9kQLLjB0/u/gQ1xC1RCk+qj4I79a9bVhmyNEV+Es3TbHZnpxXE
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

scene_txt_set_colour() is limited to the sixteen console colours. Add
scene_txt_set_rgb() to draw a text object in any 0xRRGGBB colour. It
replaces any colour set with scene_txt_set_colour(), so the last call
wins.

Like the console colours it is not used while the object is highlighted.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 boot/scene.c   | 21 ++++++++++++++++++++-
 include/expo.h | 17 +++++++++++++++++
 2 files changed, 37 insertions(+), 1 deletion(-)

diff --git a/boot/scene.c b/boot/scene.c
index 9babd765b9f..5f7c3eae77e 100644
--- a/boot/scene.c
+++ b/boot/scene.c
@@ -258,6 +258,19 @@ int scene_txt_set_colour(struct scene *scn, uint id, enum colour_idx colour)
 	return 0;
 }
 
+int scene_txt_set_rgb(struct scene *scn, uint id, u32 rgb)
+{
+	struct scene_obj_txt *txt;
+
+	txt = scene_obj_find(scn, id, SCENEOBJT_TEXT);
+	if (!txt)
+		return log_msg_ret("find", -ENOENT);
+	txt->gen.colour_type = SCENECOL_RGB;
+	txt->gen.colour = rgb;
+
+	return 0;
+}
+
 int scene_obj_set_pos(struct scene *scn, uint id, int x, int y)
 {
 	struct scene_obj *obj;
@@ -577,7 +590,13 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 				vid_priv->colour_bg);
 	} else if (gen->colour_type != SCENECOL_NONE) {
 		tinted = true;
-		vidconsole_push_colour(cons, gen->colour, back, &old);
+		vidconsole_push_colour(cons, fore, back, &old);
+		if (gen->colour_type == SCENECOL_RGB)
+			vid_priv->colour_fg = video_rgb_to_colour(vid_priv,
+								  gen->colour);
+		else
+			vid_priv->colour_fg = video_index_to_colour(vid_priv,
+								    gen->colour);
 		/* only the foreground is changed */
 		vid_priv->colour_bg = old.colour_bg;
 	}
diff --git a/include/expo.h b/include/expo.h
index 4d5d8b2a4cc..da156c54ce9 100644
--- a/include/expo.h
+++ b/include/expo.h
@@ -352,10 +352,12 @@ struct scene_obj_img {
  *
  * @SCENECOL_NONE: Use the default colour
  * @SCENECOL_INDEX: Use a console colour, enum colour_idx
+ * @SCENECOL_RGB: Use an RGB value as 0xRRGGBB
  */
 enum scene_colour_t {
 	SCENECOL_NONE,
 	SCENECOL_INDEX,
+	SCENECOL_RGB,
 };
 
 /**
@@ -833,6 +835,21 @@ int scene_txted_set_font(struct scene *scn, uint id, const char *font_name,
  */
 int scene_txt_set_colour(struct scene *scn, uint id, enum colour_idx colour);
 
+/**
+ * scene_txt_set_rgb() - Set the foreground colour of a text object to an RGB
+ *
+ * Similar to scene_txt_set_colour() but allows any colour rather than one
+ * of the console colours. It replaces any colour set with
+ * scene_txt_set_colour(). The colour is ignored while the object is
+ * highlighted.
+ *
+ * @scn: Scene to update
+ * @id: ID of text object to update
+ * @rgb: Foreground colour to use as 0xRRGGBB
+ * Return: 0 if OK, -ENOENT if @id is not a text object
+ */
+int scene_txt_set_rgb(struct scene *scn, uint id, u32 rgb);
+
 /**
  * scene_obj_set_pos() - Set the postion of an object
  *

-- 
2.56.1

