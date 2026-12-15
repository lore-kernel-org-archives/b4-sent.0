From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:25 +0100
Subject: [PATCH v2 02/18] test: expo: Add a test for menu section headers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-2-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=4446;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=p9PQ1AkfYJEQlNeMJnfIgN3E7Sl4U7ChBWGI5L0sshI=;
 b=oLLMSabwl3cITlLmrCF4TE1lnl+w1hteUPYTnrpkbSpEO5rsnSsIOUy8UoGUAj4miZyf9Ob3K
 dMRf/eB855FDFZ91cMBTTzlIV+Ew6xsSZNxIHVJam3rqX7B387zyyU5
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that up/down and the initial selection skip a SCENEMIF_HEADER item,
that there is no action when nothing selectable is left in either
direction and that scene_menu_select_item() refuses a header.

Check that selecting while a header is current does nothing and that a
header cannot be given a key ID.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 test/boot/expo.c | 98 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 98 insertions(+)

diff --git a/test/boot/expo.c b/test/boot/expo.c
index ddfb739f9cf..4768cb96ecd 100644
--- a/test/boot/expo.c
+++ b/test/boot/expo.c
@@ -52,6 +52,10 @@ enum {
 	STR_ITEM2_KEY,
 	STR_ITEM2_PREVIEW,
 
+	STR_ITEM3_LABEL,
+
+	STR_ITEM4_LABEL,
+
 	/* menu items */
 	ITEM1,
 	ITEM1_LABEL,
@@ -65,6 +69,12 @@ enum {
 	ITEM2_KEY,
 	ITEM2_PREVIEW,
 
+	ITEM3,
+	ITEM3_LABEL,
+
+	ITEM4,
+	ITEM4_LABEL,
+
 	/* pointer to current item */
 	POINTER_TEXT,
 };
@@ -857,3 +867,91 @@ static int expo_test_build(struct unit_test_state *uts)
 	return 0;
 }
 BOOTSTD_TEST(expo_test_build, UTF_DM);
+
+/* Test section headers in a menu */
+static int expo_menu_header(struct unit_test_state *uts)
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
+	/* a header cannot have a key, as it would never fire */
+	ut_assert(scene_txt_str(scn, "key", ITEM1_KEY, STR_ITEM1_KEY, "1",
+				NULL) > 0);
+	ut_asserteq(-EINVAL,
+		    scene_menuitem(scn, OBJ_MENU, "bad", ITEM1_DESC, ITEM1_KEY,
+				   ITEM1_LABEL, 0, 0, SCENEMIF_HEADER, NULL));
+
+	/* the first selectable item is current, not the header before it */
+	ut_assertok(scene_arrange(scn));
+	ut_asserteq(ITEM2, menu->cur_item_id);
+
+	/* a header cannot be selected directly */
+	ut_asserteq(-EINVAL, scene_menu_select_item(scn, OBJ_MENU, ITEM1));
+	ut_asserteq(ITEM2, menu->cur_item_id);
+
+	/* down skips the second header */
+	ut_assertok(expo_set_scene_id(exp, SCENE1));
+	ut_assertok(expo_send_key(exp, BKEY_DOWN));
+	ut_assertok(expo_action_get(exp, &act));
+	ut_asserteq(EXPOACT_POINT_ITEM, act.type);
+	ut_asserteq(ITEM4, act.select.id);
+	ut_assertok(scene_menu_select_item(scn, OBJ_MENU, ITEM4));
+
+	/* nothing selectable below: no action */
+	ut_assertok(expo_send_key(exp, BKEY_DOWN));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+
+	/* up skips the header again */
+	ut_assertok(expo_send_key(exp, BKEY_UP));
+	ut_assertok(expo_action_get(exp, &act));
+	ut_asserteq(ITEM2, act.select.id);
+	ut_assertok(scene_menu_select_item(scn, OBJ_MENU, ITEM2));
+
+	/* nothing selectable above: the leading header gives no action */
+	ut_assertok(expo_send_key(exp, BKEY_UP));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+
+	/* selecting a selectable item works... */
+	ut_assertok(expo_send_key(exp, BKEY_SELECT));
+	ut_assertok(expo_action_get(exp, &act));
+	ut_asserteq(EXPOACT_SELECT, act.type);
+	ut_asserteq(ITEM2, act.select.id);
+
+	/* ...but selecting while a header is current does nothing */
+	menu->cur_item_id = ITEM1;
+	ut_assertok(expo_send_key(exp, BKEY_SELECT));
+	ut_asserteq(-EAGAIN, expo_action_get(exp, &act));
+
+	expo_destroy(exp);
+	ut_assertok(ut_check_delta(start_mem));
+
+	return 0;
+}
+BOOTSTD_TEST(expo_menu_header, UTF_DM | UTF_SCAN_FDT);

-- 
2.56.1

