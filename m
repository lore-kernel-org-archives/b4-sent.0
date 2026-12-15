From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:30 +0100
Subject: [PATCH v2 07/18] test: expo: Test a text object with its own
 colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-7-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=2877;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=tjyK/DB1z2uIN1lCm7A0VsnU+hjyheMN4nc05I/Oe5c=;
 b=zNR32pegprX4w3mJpbfUfA8ZywwY4uixtIa3SrGtFNGSiDKF2J6+nLYHDqoV/V3T40dgZNLsu
 3D+X+qrXfg3AGv2D9DNYhZxUoyvSwoG8P0kn7fjhtjgp6i+N7LzYrFA
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_txt_colour() to check that scene_txt_set_colour() records the
colour on a text object and that it changes what is rendered.

The TrueType console used by sandbox only supports black and white so check
that the text renders differently to the default.

Returns -ENOENT for a non-box object or an unknown ID.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 58 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 58 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index db79081a84e..7b7fff9958e 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1026,3 +1026,61 @@ static int expo_menu_wrap(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_menu_wrap, UTF_DM | UTF_SCAN_FDT);
+
+/* Test giving a text object its own colour */
+static int expo_txt_colour(struct unit_test_state *uts)
+{
+	struct video_priv *vid_priv;
+	struct scene_obj_txt *txt;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	u32 old_fg;
+	int default_size, size;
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
+	/* render with the default colour */
+	ut_asserteq(SCENECOL_NONE, txt->gen.colour_type);
+	ut_assertok(expo_render(exp));
+	default_size = video_compress_fb(uts, dev, false);
+	ut_asserteq(652, default_size);
+
+	/*
+	 * The TrueType console used by sandbox only does black and white
+	 * so check that the text no longer renders as it did before.
+	 */
+	ut_assertok(scene_txt_set_colour(scn, OBJ_TEXT, VID_LIGHT_BLUE));
+	ut_asserteq(SCENECOL_INDEX, txt->gen.colour_type);
+	ut_asserteq(VID_LIGHT_BLUE, txt->gen.colour);
+	ut_assertok(expo_render(exp));
+	size = video_compress_fb(uts, dev, false);
+	ut_assert(size != default_size);
+
+	/* black is the default foreground, so the text is as it was */
+	ut_assertok(scene_txt_set_colour(scn, OBJ_TEXT, VID_BLACK));
+	ut_assertok(expo_render(exp));
+	ut_asserteq(default_size, video_compress_fb(uts, dev, false));
+
+	/* the video device's own colour is left as it was */
+	ut_asserteq(old_fg, vid_priv->colour_fg);
+
+	/* only text objects have a colour */
+	ut_asserteq(-ENOENT, scene_txt_set_colour(scn, 9999, VID_RED));
+	ut_asserteq(-ENOENT, scene_txt_set_colour(scn, OBJ_MENU, VID_RED));
+
+	expo_destroy(exp);
+	return 0;
+}
+BOOTSTD_TEST(expo_txt_colour, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

