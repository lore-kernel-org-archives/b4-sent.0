From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:27 +0100
Subject: [PATCH v2 04/18] test: expo: Test menu wrap-around
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-4-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3491;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=UFnmjQ5XFNwskcIkaODo7XYqg8xWzmq57cU94ng/7/E=;
 b=bKF5PDexJJr4LvG136aI5dLGfJ/s6aN9ytmeq1wKpkbJbaRfyzMOa3HybSF2Mzd07IOgWvaqo
 cSYvlRaGzZgBXwQ2CDu/2ZR8VZknJYTB8G/l56Jw5SINXfT+MycFmC+
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add expo_menu_wrap() to check that the highlight stops at the ends by
default and that with wrapping enabled skips the section headers.

Check it's also skipping the section header and that scene_menu_set_wrap()
returns -ENOENT for an object which is not a menu.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 71 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 71 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index 4768cb96ecd..db79081a84e 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -955,3 +955,74 @@ static int expo_menu_header(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_menu_header, UTF_DM | UTF_SCAN_FDT);
+
+/* Test wrapping around the ends of a menu with up/down keys */
+static int expo_menu_wrap(struct unit_test_state *uts)
+{
+	struct scene_obj_menu *menu;
+	struct expo_action act;
+	struct scene *scn;
+	struct expo *exp;
+	ulong start_mem;
+
+	start_mem = ut_check_free();
+
+	ut_assertok(expo_new(EXPO_NAME, NULL, &exp));
+	ut_assert(scene_new(exp, SCENE_NAME1, SCENE1, &scn) > 0);
+	ut_assert(scene_menu(scn, "main", OBJ_MENU, &menu) > 0);
+
+	/* header, item, header, item */
+	ut_assert(scene_txt_str(scn, "h1", ITEM1_LABEL, STR_ITEM1_LABEL, "A",
+				NULL) > 0);
+	ut_assert(scene_menuitem(scn, OBJ_MENU, "hdr1", ITEM1, 0, ITEM1_LABEL,
+				 0, 0, SCENEMIF_HEADER, NULL) > 0);
+	ut_assert(scene_txt_str(scn, "l2", ITEM2_LABEL, STR_ITEM2_LABEL, "B",
+				NULL) > 0);
+	ut_assert(scene_menuitem(scn, OBJ_MENU, "item2", ITEM2, 0, ITEM2_LABEL,
+				 0, 0, 0, NULL) > 0);
+	ut_assert(scene_txt_str(scn, "h3", ITEM3_LABEL, STR_ITEM3_LABEL, "C",
+				NULL) > 0);
+	ut_assert(scene_menuitem(scn, OBJ_MENU, "hdr3", ITEM3, 0, ITEM3_LABEL,
+				 0, 0, SCENEMIF_HEADER, NULL) > 0);
+	ut_assert(scene_txt_str(scn, "l4", ITEM4_LABEL, STR_ITEM4_LABEL, "D",
+				NULL) > 0);
+	ut_assert(scene_menuitem(scn, OBJ_MENU, "item4", ITEM4, 0, ITEM4_LABEL,
+				 0, 0, 0, NULL) > 0);
+
+	ut_assertok(scene_arrange(scn));
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+
+	/* only menus can wrap */
+	ut_asserteq(-ENOENT, scene_menu_set_wrap(scn, ITEM2, true));
+
+	/* by default the highlight stops at the first item */
+	ut_assertok(expo_send_key(exp, BKEY_UP));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+
+	/* with wrapping, up goes to the last item, skipping the headers */
+	ut_assertok(scene_menu_set_wrap(scn, OBJ_MENU, true));
+	ut_assertok(expo_send_key(exp, BKEY_UP));
+	ut_assertok(expo_action_get(exp, &act));
+	ut_asserteq(EXPOACT_POINT_ITEM, act.type);
+	ut_asserteq(ITEM4, act.select.id);
+	ut_assertok(scene_menu_select_item(scn, OBJ_MENU, ITEM4));
+
+	/* and down from the last goes back to the first */
+	ut_assertok(expo_send_key(exp, BKEY_DOWN));
+	ut_assertok(expo_action_get(exp, &act));
+	ut_asserteq(ITEM2, act.select.id);
+
+	/* make the last item a header: now only one item is selectable */
+	ut_assertok(scene_menu_select_item(scn, OBJ_MENU, ITEM2));
+	scene_menuitem_find(menu, ITEM4)->flags |= SCENEMIF_HEADER;
+	ut_assertok(expo_send_key(exp, BKEY_DOWN));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+	ut_assertok(expo_send_key(exp, BKEY_UP));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+
+	expo_destroy(exp);
+	ut_assertok(ut_check_delta(start_mem));
+
+	return 0;
+}
+BOOTSTD_TEST(expo_menu_wrap, UTF_DM | UTF_SCAN_FDT);

-- 
2.56.1

