From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 14:16:26 +0100
Subject: [PATCH v2 03/18] expo: Allow menus to wrap around
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-expo-colours-v2-3-1e92e78a87d6@protonmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797340619; l=3992;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=NgzUxo0tExribITvXSoptgUZf5HoaLLA0GHpDMbPFWM=;
 b=p7qe0XKLo2jcujMcDTTWyGCV5GXPa6i3IIz3Iugcza3BmZukpNZcp0/ieiKC826RAf0AYjiJK
 1jrrwTeJ1iYCtU+1mw7XeGj6HqrFxJq244HlRNFhB1U9lLjdhJ5zCt0
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add scene_menu_set_wrap() so that pressing down on the last selectable
item moves to the first and up on the first moves to the last. Section
headers are skipped as before.

This is off by default so existing menus behave as before.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
Reviewed-by: Simon Glass <sjg@chromium.org>
---
 boot/scene_menu.c    | 26 +++++++++++++++++++++++---
 doc/develop/expo.rst |  3 +++
 include/expo.h       | 14 ++++++++++++++
 3 files changed, 40 insertions(+), 3 deletions(-)

diff --git a/boot/scene_menu.c b/boot/scene_menu.c
index ed20c7bc8f6..772e37ea5be 100644
--- a/boot/scene_menu.c
+++ b/boot/scene_menu.c
@@ -380,7 +380,9 @@ static struct scene_menitem *scene_menu_find_key(struct scene *scn,
 /**
  * menu_step() - find the next selectable item above or below the current one
  *
- * Section headers are skipped
+ * Section headers are skipped. If the menu wraps, the search continues from the
+ * other end, stopping at @cur so that a menu with nothing else selectable
+ * does not loop forever.
  *
  * @menu: Menu to search
  * @cur: Current item
@@ -397,9 +399,14 @@ static struct scene_menitem *menu_step(const struct scene_obj_menu *menu,
 		struct scene_menitem *item;
 
 		pos = down ? pos->next : pos->prev;
-		if (pos == head)
-			return NULL;
+		if (pos == head) {
+			if (!menu->wrap)
+				return NULL;
+			pos = down ? head->next : head->prev;
+		}
 		item = list_entry(pos, struct scene_menitem, sibling);
+		if (item == cur)
+			return NULL;
 		if (!(item->flags & SCENEMIF_HEADER))
 			return item;
 	}
@@ -659,3 +666,16 @@ int scene_menu_render_deps(struct scene *scn, struct scene_obj_menu *menu)
 
 	return 0;
 }
+
+int scene_menu_set_wrap(struct scene *scn, uint id, bool wrap)
+{
+	struct scene_obj_menu *menu;
+
+	menu = scene_obj_find(scn, id, SCENEOBJT_MENU);
+	if (!menu)
+		return log_msg_ret("menu", -ENOENT);
+
+	menu->wrap = wrap;
+
+	return 0;
+}
diff --git a/doc/develop/expo.rst b/doc/develop/expo.rst
index 86c87b3a2c6..413a0192458 100644
--- a/doc/develop/expo.rst
+++ b/doc/develop/expo.rst
@@ -68,6 +68,9 @@ A menu item flagged `SCENEMIF_HEADER` is a section header. Pass the flag in the
 other item, however, it is never highlighted or selected, so the user can only
 move between the items around it. A header cannot have a key ID.
 
+By default the highlight stops at the first and last selectable item. Call
+`scene_menu_set_wrap()` to make up/down wrap around instead.
+
 A `textline object` contains a label and an editable string.
 
 A `box object` is a rectangle with a given line width. It is not filled.
diff --git a/include/expo.h b/include/expo.h
index 3127b4fd5f2..46eb6b8e833 100644
--- a/include/expo.h
+++ b/include/expo.h
@@ -391,6 +391,7 @@ struct scene_obj_txt {
  * @title_id: ID of the title text, or 0 if none
  * @cur_item_id: ID of the current menu item, or 0 if none
  * @pointer_id: ID of the object pointing to the current selection
+ * @wrap: true to move from the last item to the first, and back, on up/down
  * @item_head: List of items in the menu
  */
 struct scene_obj_menu {
@@ -398,6 +399,7 @@ struct scene_obj_menu {
 	uint title_id;
 	uint cur_item_id;
 	uint pointer_id;
+	bool wrap;
 	struct list_head item_head;
 };
 
@@ -926,6 +928,18 @@ int scene_menu_select_item(struct scene *scn, uint id, uint sel_id);
  */
 int scene_menu_get_cur_item(struct scene *scn, uint id);
 
+/**
+ * scene_menu_set_wrap() - set whether up/down wrap around the ends of a menu
+ *
+ * By default the highlight stops at the first and last selectable item.
+ *
+ * @scn: Scene to update
+ * @id: ID of menu object to update
+ * @wrap: true to wrap around
+ * Return: 0 if OK, -ENOENT if @id is not a menu
+ */
+int scene_menu_set_wrap(struct scene *scn, uint id, bool wrap);
+
 /**
  * scene_obj_get_hw() - Get width and height of an object in a scene
  *

-- 
2.56.1

