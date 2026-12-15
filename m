From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:32 +0100
Subject: [PATCH v2 09/18] test: expo: Test a text object with an RGB colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-9-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=2917;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=5OfAYfU90bcTAGZQccdeDT90mvJS8kWbel/2tjceSEw=;
 b=pL9ipnz2Qqu4em9oc9ZREvvD24ISs3pt1vT4rioeIlTe+dI7/isfm2TAorNAAyKohIT+zh204
 I7H7GDOEHMqB0alvJ6E0CmlrSHLBFw02SXuiHKPVRcjNsyWM2ccATB6
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_txt_rgb() to check that scene_txt_set_rgb() records the colour on
a text object.

Check it returns -ENOENT for an unknown ID and that rendering leaves the
video device's own foreground colour as it was.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 61 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 61 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index 7b7fff9958e..a895a22b97f 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1084,3 +1084,64 @@ static int expo_txt_colour(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_txt_colour, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);
+
+/* Test giving a text object an RGB colour */
+static int expo_txt_rgb(struct unit_test_state *uts)
+{
+	struct video_priv *vid_priv;
+	struct scene_obj_txt *txt;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	int default_size;
+	u32 old_fg;
+
+	ut_assertok(uclass_first_device_err(UCLASS_VIDEO, &dev));
+	vid_priv = dev_get_uclass_priv(dev);
+	old_fg = vid_priv->colour_fg;
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assertok(expo_set_display(exp, dev));
+
+	ut_assert(scene_txt_str(scn, "text", OBJ_TEXT, STR_TEXT, "my string",
+				&txt) > 0);
+	ut_assertok(scene_obj_set_pos(scn, OBJ_TEXT, 50, 50));
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+
+	ut_assertok(expo_render(exp));
+	default_size = video_compress_fb(uts, dev, false);
+
+	/*
+	 * The TrueType console used by sandbox only does black and white
+	 * so check that the text no longer renders as it did before.
+	 */
+	ut_assertok(scene_txt_set_rgb(scn, OBJ_TEXT, 0xc9d1d9));
+	ut_asserteq(SCENECOL_RGB, txt->gen.colour_type);
+	ut_asserteq(0xc9d1d9, txt->gen.colour);
+	ut_assertok(expo_render(exp));
+	ut_assert(default_size != video_compress_fb(uts, dev, false));
+
+	/* the video device's own colour is left as it was */
+	ut_asserteq(old_fg, vid_priv->colour_fg);
+
+	/* setting a console colour replaces it and vice versa */
+	ut_assertok(scene_txt_set_colour(scn, OBJ_TEXT, VID_BLACK));
+	ut_asserteq(SCENECOL_INDEX, txt->gen.colour_type);
+	ut_assertok(expo_render(exp));
+	ut_asserteq(default_size, video_compress_fb(uts, dev, false));
+	ut_assertok(scene_txt_set_rgb(scn, OBJ_TEXT, 0x000000));
+	ut_asserteq(SCENECOL_RGB, txt->gen.colour_type);
+	ut_assertok(expo_render(exp));
+	ut_asserteq(default_size, video_compress_fb(uts, dev, false));
+
+	/* only text objects have a colour */
+	ut_assert(scene_menu(scn, "main", OBJ_MENU, NULL) > 0);
+	ut_asserteq(-ENOENT, scene_txt_set_rgb(scn, 9999, 0));
+	ut_asserteq(-ENOENT, scene_txt_set_rgb(scn, OBJ_MENU, 0));
+
+	expo_destroy(exp);
+
+	return 0;
+}
+BOOTSTD_TEST(expo_txt_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

