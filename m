From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:24 +0100
Subject: [PATCH v2 01/18] expo: Add section headers to menus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-1-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=5984;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=GxP/mxvObSdM9I7DkoHUs4AHA0BNgPKq70VbbQKPewM=;
 b=rdI8HdaZAysX0v8n5hD7Nrwb+5aADRRPu0M9P++BW9tBV2Rq3zvTlOS8IA8nlG7TGtlsR+Idc
 QRBcYM9OVyJA+LAJh/c1MGJuY+l3Ku6aJiTmBsVT+HssrAXzoO0JLQq
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add SCENEMIF_HEADER, a menu item flag for an item which is laid out and
shown like any other but is never highlighted or selected. A header is
created by passing the flag in the 'flags' argument of scene_menuitem().

Up/down skip over a header, the initial selection skips it, and
scene_menu_select_item() refuses it. A header cannot have a key ID, since
the key could never fire, so scene_menuitem() rejects that.

Move the search for the next item into a menu_step() helper, which also
skips headers. A cur_item_id which is not found is not treated as a header
here, so it is still rejected by menu_point_to_item() as before.

This lets a menu group its items under titles.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 boot/scene_menu.c    | 55 +++++++++++++++++++++++++++++++++++++++++++---------
 doc/develop/expo.rst |  5 +++++
 include/expo.h       |  2 ++
 3 files changed, 53 insertions(+), 9 deletions(-)

diff --git a/boot/scene_menu.c b/boot/scene_menu.c
index 23404172093..ed20c7bc8f6 100644
--- a/boot/scene_menu.c
+++ b/boot/scene_menu.c
@@ -277,7 +277,7 @@ int scene_menu_arrange(struct scene *scn, struct expo_arrange_info *arr,
 			y += height;
 
 		/* select an item if not done already */
-		if (!sel_id)
+		if (!sel_id && !(item->flags & SCENEMIF_HEADER))
 			sel_id = item->id;
 
 		selected = sel_id == item->id;
@@ -377,6 +377,34 @@ static struct scene_menitem *scene_menu_find_key(struct scene *scn,
 	return NULL;
 }
 
+/**
+ * menu_step() - find the next selectable item above or below the current one
+ *
+ * Section headers are skipped
+ *
+ * @menu: Menu to search
+ * @cur: Current item
+ * @down: true to search downwards, false to search upwards
+ * Return: next selectable item, or NULL if there is none in that direction
+ */
+static struct scene_menitem *menu_step(const struct scene_obj_menu *menu,
+				       const struct scene_menitem *cur, bool down)
+{
+	const struct list_head *head = &menu->item_head;
+	const struct list_head *pos = &cur->sibling;
+
+	for (;;) {
+		struct scene_menitem *item;
+
+		pos = down ? pos->next : pos->prev;
+		if (pos == head)
+			return NULL;
+		item = list_entry(pos, struct scene_menitem, sibling);
+		if (!(item->flags & SCENEMIF_HEADER))
+			return item;
+	}
+}
+
 int scene_menu_send_key(struct scene *scn, struct scene_obj_menu *menu, int key,
 			struct expo_action *event)
 {
@@ -401,27 +429,27 @@ int scene_menu_send_key(struct scene *scn, struct scene_obj_menu *menu, int key,
 
 	switch (key) {
 	case BKEY_UP:
-		if (item != list_first_entry(&menu->item_head,
-					     struct scene_menitem, sibling)) {
-			item = list_entry(item->sibling.prev,
-					  struct scene_menitem, sibling);
+		item = menu_step(menu, cur, false);
+		if (item) {
 			event->type = EXPOACT_POINT_ITEM;
 			event->select.id = item->id;
 			log_debug("up to item %d\n", event->select.id);
 		}
 		break;
 	case BKEY_DOWN:
-		if (!list_is_last(&item->sibling, &menu->item_head)) {
-			item = list_entry(item->sibling.next,
-					  struct scene_menitem, sibling);
+		item = menu_step(menu, cur, true);
+		if (item) {
 			event->type = EXPOACT_POINT_ITEM;
 			event->select.id = item->id;
 			log_debug("down to item %d\n", event->select.id);
 		}
 		break;
 	case BKEY_SELECT:
+		/* a section header is never selected */
+		if (cur->flags & SCENEMIF_HEADER)
+			break;
 		event->type = EXPOACT_SELECT;
-		event->select.id = item->id;
+		event->select.id = cur->id;
 		log_debug("select item %d\n", event->select.id);
 		break;
 	case BKEY_QUIT:
@@ -456,6 +484,10 @@ int scene_menuitem(struct scene *scn, uint menu_id, const char *name, uint id,
 	if (!menu)
 		return log_msg_ret("find", -ENOENT);
 
+	/* a header is never selected, so a key would never fire */
+	if ((flags & SCENEMIF_HEADER) && key_id)
+		return log_msg_ret("hky", -EINVAL);
+
 	/* Check that the text ID is valid */
 	if (!scene_obj_find(scn, label_id, SCENEOBJT_TEXT))
 		return log_msg_ret("txt", -EINVAL);
@@ -529,12 +561,17 @@ int scene_menu_set_pointer(struct scene *scn, uint id, uint pointer_id)
 int scene_menu_select_item(struct scene *scn, uint id, uint cur_item_id)
 {
 	struct scene_obj_menu *menu;
+	const struct scene_menitem *item;
 	int ret;
 
 	menu = scene_obj_find(scn, id, SCENEOBJT_MENU);
 	if (!menu)
 		return log_msg_ret("menu", -ENOENT);
 
+	item = scene_menuitem_find(menu, cur_item_id);
+	if (item && (item->flags & SCENEMIF_HEADER))
+		return log_msg_ret("hdr", -EINVAL);
+
 	ret = menu_point_to_item(menu, cur_item_id);
 	if (ret)
 		return log_msg_ret("msi", ret);
diff --git a/doc/develop/expo.rst b/doc/develop/expo.rst
index b94340e9a8d..86c87b3a2c6 100644
--- a/doc/develop/expo.rst
+++ b/doc/develop/expo.rst
@@ -63,6 +63,11 @@ select the item), label and description. All three are shown in a single line
 within the menu. Items can also have a preview image, which is shown when the
 item is highlighted.
 
+A menu item flagged `SCENEMIF_HEADER` is a section header. Pass the flag in the
+`flags` argument of `scene_menuitem()`. A header is laid out and shown like any
+other item, however, it is never highlighted or selected, so the user can only
+move between the items around it. A header cannot have a key ID.
+
 A `textline object` contains a label and an editable string.
 
 A `box object` is a rectangle with a given line width. It is not filled.
diff --git a/include/expo.h b/include/expo.h
index 4dee479e9a0..3127b4fd5f2 100644
--- a/include/expo.h
+++ b/include/expo.h
@@ -405,9 +405,11 @@ struct scene_obj_menu {
  * enum scene_menuitem_flags_t - flags for menu items
  *
  * @SCENEMIF_GAP_BEFORE: Add a gap before this item
+ * @SCENEMIF_HEADER: Item is a section header (shown but never selectable)
  */
 enum scene_menuitem_flags_t {
 	SCENEMIF_GAP_BEFORE	= 1 << 0,
+	SCENEMIF_HEADER		= 1 << 1,
 };
 
 /**

-- 
2.56.1

