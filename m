From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:36 +0100
Subject: [PATCH v2 13/18] test: expo: Test setting the highlight colours
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-13-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3156;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=PbPAyIWThy9YvPJiVZfnYnjiqMIYIIiRMtebDoEtDOk=;
 b=SwhvJjfHACXM7o44CxlWqYD7sVJ4x9sjDCdJQt+KzKQmRE/RM1+WckeGrgrg/YCJaVjKRfuk1
 RYtkTInDrJXDnbdYEupMR8DyzrEpFIpvErCvUYdqxADpT+Tm44Fnl2a
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_highlight_rgb() to check that expo_set_highlight_rgb() records
both colours and that the highlight bar of a selected menu item is drawn in
the chosen background colour.

Check that rendering a menu with a highlight leaves the video device's own
foreground and background colours as they were.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 67 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 67 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index 58a7e14073c..48284742b08 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -1211,3 +1211,70 @@ static int expo_box_rgb(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_box_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);
+
+/* Test setting the colours of the highlight bar */
+static int expo_highlight_rgb(struct unit_test_state *uts)
+{
+	struct scene_obj_menu *menu;
+	struct video_priv *vid_priv;
+	struct scene_obj *obj;
+	struct scene *scn;
+	struct udevice *dev;
+	struct expo *exp;
+	u32 old_fg, old_bg, bar;
+	int x, y;
+
+	ut_assertok(uclass_first_device_err(UCLASS_VIDEO, &dev));
+	vid_priv = dev_get_uclass_priv(dev);
+	old_fg = vid_priv->colour_fg;
+	old_bg = vid_priv->colour_bg;
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assertok(expo_set_display(exp, dev));
+	exp->show_highlight = true;
+
+	ut_assert(scene_menu(scn, "main", OBJ_MENU, &menu) > 0);
+	ut_assert(scene_txt_str(scn, "label1", ITEM1_LABEL, STR_ITEM1_LABEL,
+				"Play", NULL) > 0);
+	ut_assert(scene_menuitem(scn, OBJ_MENU, "item1", ITEM1, 0,
+				 ITEM1_LABEL, 0, 0, 0, NULL) > 0);
+	ut_assertok(scene_obj_set_bbox(scn, OBJ_MENU, 50, 100, 250, 200));
+	scene_set_highlight_id(scn, OBJ_MENU);
+	ut_assertok(scene_menu_select_item(scn, OBJ_MENU, ITEM1));
+	ut_assertok(scene_arrange(scn));
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+
+	/* give the label a size, so the bar has some and pick a point on it */
+	ut_assertok(scene_obj_set_bbox(scn, ITEM1_LABEL, 60, 110, 240, 130));
+	obj = scene_obj_find(scn, ITEM1_LABEL, SCENEOBJT_NONE);
+	ut_assertnonnull(obj);
+	ut_asserteq(SCENEOF_POINT, obj->flags & SCENEOF_POINT);
+	x = 230;
+	y = 112;
+
+	/* by default the bar is the reverse of the normal colours */
+	ut_assert(!exp->has_hl_rgb);
+	ut_assertok(expo_render(exp));
+	bar = get_pixel(vid_priv, x, y);
+
+	expo_set_highlight_rgb(exp, 0x1f6feb, 0xffffff);
+	ut_assert(exp->has_hl_rgb);
+	ut_asserteq(0x1f6feb, exp->hl_bg_rgb);
+	ut_asserteq(0xffffff, exp->hl_fg_rgb);
+
+	/* the bar now uses the chosen colour */
+	ut_assertok(expo_render(exp));
+	ut_asserteq(video_rgb_to_colour(vid_priv, 0x1f6feb),
+		    get_pixel(vid_priv, x, y));
+	ut_assert(bar != get_pixel(vid_priv, x, y));
+
+	/* the video device's own colours are left as they were */
+	ut_asserteq(old_fg, vid_priv->colour_fg);
+	ut_asserteq(old_bg, vid_priv->colour_bg);
+
+	expo_destroy(exp);
+
+	return 0;
+}
+BOOTSTD_TEST(expo_highlight_rgb, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.56.1

