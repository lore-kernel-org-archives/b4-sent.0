From: Bin Luo <luob87709@gmail.com>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>
Cc: linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 1/3] gpio: sim: serialize configfs dependency locking and
 reject hog while live
Date: Tue, 22 Dec 2026 20:43:04 +0800
Message-ID: <20261222124303.496-2-luob87709@gmail.com>
In-Reply-To: <20261222124303.496-1-luob87709@gmail.com>
References: <20261222124303.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797943383; l=7569;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=sf6pEYitwno1oeea3FB5v36Qbg6Ytt/A2YGINeW0qHo=;
 b=UarGQQtVhQXLBnQfkkTx8GKjwc7blCt27w5fcirsHbOiJFzGGirvpWzZPaDc+ZyArRlkBO/vp
 iifaCNSBK10D0o2zyGVRyLdMVkBKEuSB6IyiXN6UhYyUtkWD1OtveG6
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

gpio_sim_device_lockup_configfs() traverses dev->bank_list,
bank->line_list, and line->hog outside dev->lock in
gpio_sim_device_config_live_store(), while all configfs make_group(),
make_item(), and release() callbacks mutate and free those entries under
dev->lock.

In addition, three related configfs dependency mismatches exist:

1. Concurrent live_store() writes racing with mkdir/rmdir of bank, line,
   or hog entries traverse unlinked or freed list entries without
   synchronization, causing KASAN slab-use-after-free, list-poison
   general protection faults, and configfs_depend_item_unlocked()
   warnings or NULL ci_group dereferences.
2. gpio_sim_line_config_make_hog_item() does not reject hog creation
   while the device is live. Creating a hog after setting live=1 causes
   the subsequent live=0 undepend pass to call
   configfs_undepend_item_unlocked() on the newly created hog item whose
   s_dependent_count is 0, triggering BUG_ON(sd->s_dependent_count < 1)
   in configfs_undepend_item() while holding configfs_dirent_lock.
3. Banks without any line subdirectories are skipped by
   gpio_sim_device_lockup_configfs(), allowing rmdir of an active bank
   while live=1.

Serialize configfs dependency locking under subsys->su_mutex followed by
dev->lock (matching configfs mkdir/rmdir lock order so target->ci_group
cannot race with link_obj()/unlink_obj()), release su_mutex before
calling gpio_sim_device_activate() while keeping dev->lock held, track
depended items per bank/line/hog so partial lockup failures and
activation failures roll back cleanly without undepending an undepended
item, depend on empty bank groups as leaf entries, and reject
gpio_sim_line_config_make_hog_item() with -EBUSY when the device is
live.

Fixes: 8bd76b3d3f3a ("gpio: sim: lock up configfs that an instantiated device depends on")
Fixes: 015b7dae084f ("gpio: sim: lock hog configfs items if present")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/gpio/gpio-sim.c | 126 ++++++++++++++++++++++++++++++++--------
 1 file changed, 101 insertions(+), 25 deletions(-)

diff --git a/drivers/gpio/gpio-sim.c b/drivers/gpio/gpio-sim.c
index 01ef8e2..8e10102 100644
--- a/drivers/gpio/gpio-sim.c
+++ b/drivers/gpio/gpio-sim.c
@@ -593,6 +593,7 @@ struct gpio_sim_bank {
 	struct list_head line_list;
 
 	struct fwnode_handle *swnode;
+	bool depended;
 };
 
 static struct gpio_sim_bank *to_gpio_sim_bank(struct config_item *item)
@@ -627,6 +628,7 @@ struct gpio_sim_line {
 
 	/* There can only be one hog per line. */
 	struct gpio_sim_hog *hog;
+	bool depended;
 };
 
 static struct gpio_sim_line *to_gpio_sim_line(struct config_item *item)
@@ -651,6 +653,7 @@ struct gpio_sim_hog {
 	char *name;
 	int dir;
 	bool active_low;
+	bool depended;
 };
 
 static struct gpio_sim_hog *to_gpio_sim_hog(struct config_item *item)
@@ -973,13 +976,58 @@ static void gpio_sim_device_deactivate(struct gpio_sim_device *dev)
 	gpio_sim_remove_swnode_recursive(swnode);
 }
 
-static void
-gpio_sim_device_lockup_configfs(struct gpio_sim_device *dev, bool lock)
+static void gpio_sim_device_unlock_configfs(struct gpio_sim_device *dev)
+{
+	struct gpio_sim_bank *bank;
+	struct gpio_sim_line *line;
+
+	lockdep_assert_held(&dev->lock);
+
+	list_for_each_entry(bank, &dev->bank_list, siblings) {
+		if (bank->depended) {
+			configfs_undepend_item_unlocked(&bank->group.cg_item);
+			bank->depended = false;
+		}
+		list_for_each_entry(line, &bank->line_list, siblings) {
+			if (line->hog && line->hog->depended) {
+				configfs_undepend_item_unlocked(&line->hog->item);
+				line->hog->depended = false;
+			}
+			if (line->depended) {
+				configfs_undepend_item_unlocked(&line->group.cg_item);
+				line->depended = false;
+			}
+		}
+	}
+}
+
+static int gpio_sim_depend_item(struct configfs_subsystem *subsys,
+				struct config_item *item, bool *depended)
+{
+	int ret;
+
+	lockdep_assert_held(&subsys->su_mutex);
+
+	if (!item->ci_group)
+		return -EBUSY;
+
+	ret = configfs_depend_item_unlocked(subsys, item);
+	if (ret)
+		return ret == -ENOENT ? -EBUSY : ret;
+
+	*depended = true;
+	return 0;
+}
+
+static int gpio_sim_device_lock_configfs(struct gpio_sim_device *dev)
 {
 	struct configfs_subsystem *subsys = dev->group.cg_subsys;
 	struct gpio_sim_bank *bank;
 	struct gpio_sim_line *line;
-	struct config_item *item;
+	int ret;
+
+	lockdep_assert_held(&subsys->su_mutex);
+	lockdep_assert_held(&dev->lock);
 
 	/*
 	 * The device only needs to depend on leaf entries. This is
@@ -987,17 +1035,33 @@ gpio_sim_device_lockup_configfs(struct gpio_sim_device *dev, bool lock)
 	 * instantiated, alive device depends on.
 	 */
 	list_for_each_entry(bank, &dev->bank_list, siblings) {
-		list_for_each_entry(line, &bank->line_list, siblings) {
-			item = line->hog ? &line->hog->item
-					 : &line->group.cg_item;
+		if (list_empty(&bank->line_list)) {
+			ret = gpio_sim_depend_item(subsys, &bank->group.cg_item,
+						   &bank->depended);
+			if (ret)
+				goto err_unlock;
+			continue;
+		}
 
-			if (lock)
-				WARN_ON(configfs_depend_item_unlocked(subsys,
-								      item));
+		list_for_each_entry(line, &bank->line_list, siblings) {
+			if (line->hog)
+				ret = gpio_sim_depend_item(subsys,
+							   &line->hog->item,
+							   &line->hog->depended);
 			else
-				configfs_undepend_item_unlocked(item);
+				ret = gpio_sim_depend_item(subsys,
+							   &line->group.cg_item,
+							   &line->depended);
+			if (ret)
+				goto err_unlock;
 		}
 	}
+
+	return 0;
+
+err_unlock:
+	gpio_sim_device_unlock_configfs(dev);
+	return ret;
 }
 
 static ssize_t
@@ -1005,6 +1069,7 @@ gpio_sim_device_config_live_store(struct config_item *item,
 				  const char *page, size_t count)
 {
 	struct gpio_sim_device *dev = to_gpio_sim_device(item);
+	struct configfs_subsystem *subsys = dev->group.cg_subsys;
 	bool live;
 	int ret;
 
@@ -1012,24 +1077,32 @@ gpio_sim_device_config_live_store(struct config_item *item,
 	if (ret)
 		return ret;
 
-	if (live)
-		gpio_sim_device_lockup_configfs(dev, true);
+	if (live) {
+		mutex_lock(&subsys->su_mutex);
+		mutex_lock(&dev->lock);
+		if (gpio_sim_device_is_live(dev)) {
+			mutex_unlock(&dev->lock);
+			mutex_unlock(&subsys->su_mutex);
+			return -EPERM;
+		}
 
-	scoped_guard(mutex, &dev->lock) {
-		if (live == gpio_sim_device_is_live(dev))
-			ret = -EPERM;
-		else if (live)
+		ret = gpio_sim_device_lock_configfs(dev);
+		mutex_unlock(&subsys->su_mutex);
+		if (!ret) {
 			ret = gpio_sim_device_activate(dev);
-		else
-			gpio_sim_device_deactivate(dev);
-	}
+			if (ret)
+				gpio_sim_device_unlock_configfs(dev);
+		}
+		mutex_unlock(&dev->lock);
+	} else {
+		guard(mutex)(&dev->lock);
 
-	/*
-	 * Undepend is required only if device disablement (live == 0)
-	 * succeeds or if device enablement (live == 1) fails.
-	 */
-	if (live == !!ret)
-		gpio_sim_device_lockup_configfs(dev, false);
+		if (!gpio_sim_device_is_live(dev))
+			return -EPERM;
+
+		gpio_sim_device_deactivate(dev);
+		gpio_sim_device_unlock_configfs(dev);
+	}
 
 	return ret ?: count;
 }
@@ -1405,6 +1478,9 @@ gpio_sim_line_config_make_hog_item(struct config_group *group, const char *name)
 
 	guard(mutex)(&dev->lock);
 
+	if (gpio_sim_device_is_live(dev))
+		return ERR_PTR(-EBUSY);
+
 	hog = kzalloc_obj(*hog);
 	if (!hog)
 		return ERR_PTR(-ENOMEM);
-- 
2.43.0


