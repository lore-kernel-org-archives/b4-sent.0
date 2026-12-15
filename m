From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:38 +0100
Subject: [PATCH v2 15/18] test: expo: Test setting the background colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-15-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=2470;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=Qi/ud/PBgknfypCyHlhV1CIQpf8RFmq5ilJutq+y6sc=;
 b=DnwZS7LRPZ7RrKExEZLSjvq5WNqRj4wcTmNg10cn8/pspt1yoOInBL7hgjmFHMHesR70Rr52L
 HEZn8NlLALKB2wJS/uO8VaY/BGTAd9J5VLcQwQH36ignchcGpHO9bso
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_bg_rgb() to check that expo_set_bg_rgb() records the colour and
that rendering leaves the video device's own background colour as it was.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 54 ++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 54 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index 48284742b08..faaae178970 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1278,3 +1278,57 @@ static int expo_highlight_rgb(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_highlight_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);
+
+/* Test setting the background colour */
+static int expo_bg_rgb(struct unit_test_state *uts)
+{
+	struct video_priv *vid_priv;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	ulong start_mem;
+	u32 old_bg, def_bg;
+
+	ut_assertok(uclass_first_device_err(UCLASS_VIDEO, &dev));
+	vid_priv = dev_get_uclass_priv(dev);
+	old_bg = vid_priv->colour_bg;
+	start_mem = ut_check_free();
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assertok(expo_set_display(exp, dev));
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+
+	/* a text object is drawn on the background as well */
+	ut_assert(scene_txt_str(scn, "text", OBJ_TEXT, STR_TEXT, "my string",
+				NULL) > 0);
+	ut_assertok(scene_obj_set_pos(scn, OBJ_TEXT, 50, 50));
+
+	/* by default the display is cleared to black or white */
+	ut_assert(!exp->has_bg_rgb);
+	ut_assertok(expo_render(exp));
+	def_bg = get_pixel(vid_priv, 0, 0);
+	ut_asserteq(old_bg, def_bg);
+	ut_asserteq(old_bg, vid_priv->colour_bg);
+
+	/* with a colour set the whole display is cleared to it */
+	expo_set_bg_rgb(exp, 0x0d1117);
+	ut_assert(exp->has_bg_rgb);
+	ut_asserteq(0x0d1117, exp->bg_rgb);
+	ut_assertok(expo_render(exp));
+	ut_assert(def_bg != get_pixel(vid_priv, 0, 0));
+	ut_asserteq(video_rgb_to_colour(vid_priv, 0x0d1117),
+		    get_pixel(vid_priv, 0, 0));
+	ut_asserteq(get_pixel(vid_priv, 0, 0),
+		    get_pixel(vid_priv, vid_priv->xsize - 1,
+			      vid_priv->ysize - 1));
+
+	/* rendering leaves the video device's own colour as it was */
+	ut_asserteq(old_bg, vid_priv->colour_bg);
+
+	expo_destroy(exp);
+	ut_assertok(ut_check_delta(start_mem));
+
+	return 0;
+}
+BOOTSTD_TEST(expo_bg_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

