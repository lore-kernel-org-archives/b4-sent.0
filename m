From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:35 +0100
Subject: [PATCH v2 12/18] expo: Allow the highlight colours to be set
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-12-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3196;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=u/pacKxcmUL1PlFhrmQG+szUgXABeW/qaFUZp6cKWMU=;
 b=N36V0eS66zDIeATbNhcvImqJfzbquJgQbUkpRxOMqKglLqy1aIas8CewQdhE0h6plm53WDjZL
 5ce//3/zOl8CLZWHyJQLFBVUVaWUwtINpDBkAWWU/HjcteavldHDzF1
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The selected menu item is drawn in reverse video. Add
expo_set_highlight_rgb() to choose the colour of the highlight bar and of
the text on it instead.

The video device's colours are put back after each item is drawn.

Also add a small helper to convert 0xRRGGBB to a display colour and use it
for boxes as well.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 boot/expo.c    |  7 +++++++
 boot/scene.c   |  6 ++++++
 include/expo.h | 18 ++++++++++++++++++
 3 files changed, 31 insertions(+)

diff --git a/boot/expo.c b/boot/expo.c
index 94413acd381..c260b219d20 100644
--- a/boot/expo.c
+++ b/boot/expo.c
@@ -241,6 +241,13 @@ int expo_render(struct expo *exp)
 	return scn ? 0 : -ECHILD;
 }
 
+void expo_set_highlight_rgb(struct expo *exp, u32 bg_rgb, u32 fg_rgb)
+{
+	exp->has_hl_rgb = true;
+	exp->hl_bg_rgb = bg_rgb;
+	exp->hl_fg_rgb = fg_rgb;
+}
+
 int expo_send_key(struct expo *exp, int key)
 {
 	struct scene *scn = NULL;
diff --git a/boot/scene.c b/boot/scene.c
index 18ecd02bfea..08ba57ffd6a 100644
--- a/boot/scene.c
+++ b/boot/scene.c
@@ -598,6 +598,12 @@ static int scene_txt_render(struct expo *exp, struct udevice *dev,
 
 		inset = exp->popup ? menu_inset : 0;
 		vidconsole_push_colour(cons, fore, back, &old);
+		if (exp->has_hl_rgb) {
+			vid_priv->colour_fg = video_rgb_to_colour(vid_priv,
+								  exp->hl_fg_rgb);
+			vid_priv->colour_bg = video_rgb_to_colour(vid_priv,
+								  exp->hl_bg_rgb);
+		}
 		video_fill_part(dev, x - inset, y,
 				obj->bbox.x1, obj->bbox.y1,
 				vid_priv->colour_bg);
diff --git a/include/expo.h b/include/expo.h
index fc1a1c97849..d38b31b3094 100644
--- a/include/expo.h
+++ b/include/expo.h
@@ -108,6 +108,9 @@ struct expo_theme {
  * @text_mode: true to use text mode for the menu (no vidconsole)
  * @popup: true to use popup menus, instead of showing all items
  * @show_highlight: show a highlight bar on the selected menu item
+ * @has_hl_rgb: true to use @hl_bg_rgb and @hl_fg_rgb for the highlight bar
+ * @hl_bg_rgb: Colour of the highlight bar as 0xRRGGBB
+ * @hl_fg_rgb: Colour of the text on the highlight bar as 0xRRGGBB
  * @priv: Private data for the controller
  * @done: Indicates that a cedit session is complete and the user has quit
  * @save: Indicates that cedit data should be saved, rather than discarded
@@ -126,6 +129,9 @@ struct expo {
 	bool text_mode;
 	bool popup;
 	bool show_highlight;
+	bool has_hl_rgb;
+	u32 hl_bg_rgb;
+	u32 hl_fg_rgb;
 	void *priv;
 	bool done;
 	bool save;
@@ -653,6 +659,18 @@ int expo_render(struct expo *exp);
  */
 void expo_set_text_mode(struct expo *exp, bool text_mode);
 
+/**
+ * expo_set_highlight_rgb() - Set the colours of the highlight bar
+ *
+ * By default the selected menu item is shown in reverse video. This selects
+ * the colours to use instead, while a menu item is selected.
+ *
+ * @exp: Expo to update
+ * @bg_rgb: Colour of the bar as 0xRRGGBB
+ * @fg_rgb: Colour of the text on the bar as 0xRRGGBB
+ */
+void expo_set_highlight_rgb(struct expo *exp, u32 bg_rgb, u32 fg_rgb);
+
 /**
  * scene_new() - create a new scene in a expo
  *

-- 
2.56.1

