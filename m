From: Bin Luo <luob87709@gmail.com>
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>
Cc: linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH 3/3] gpio: aggregator: serialize configfs dependency
 locking
Date: Tue, 22 Dec 2026 20:43:06 +0800
Message-ID: <20261222124303.496-4-luob87709@gmail.com>
In-Reply-To: <20261222124303.496-1-luob87709@gmail.com>
References: <20261222124303.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797943383; l=5421;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=4LnRdKyHg/cXXsKY892dsqou359mXkD45lerEw3ls6E=;
 b=12pLawy81ob3ILewpC3LXFZTPmETEJGy/JtXL5HrItufAhWV+9Vwp08Y8Q543WBKpDgEEiJBN
 pDmMDcePCd9CIupKX/UJ0/qZPBSu7DJhum1pKxOqTddKy9NedQq7y/A
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

gpio_aggregator_lockup_configfs() traverses aggr->list_head without
holding aggr->lock in gpio_aggregator_device_live_store(), and ignores
the return value of configfs_depend_item_unlocked(), while
gpio_aggregator_device_make_group() and gpio_aggregator_line_release()
mutate and free entries in aggr->list_head under aggr->lock.

Concurrent live_store() calls racing with mkdir/rmdir of line
directories can traverse unlinked or freed line entries or proceed after
configfs_depend_item_unlocked() returns -ENOENT, causing the subsequent
unlock pass to call configfs_undepend_item_unlocked() on an item whose
s_dependent_count is 0 and triggering BUG_ON(sd->s_dependent_count < 1)
in configfs_undepend_item() while holding configfs_dirent_lock.

Serialize configfs dependency locking under subsys->su_mutex followed by
aggr->lock (matching configfs mkdir/rmdir lock order), release su_mutex
before calling gpio_aggregator_activate() while keeping aggr->lock held,
check configfs_depend_item_unlocked() errors, and track depended lines
so partial lockup failures and activation failures roll back cleanly.

Fixes: 86f162e73d2d ("gpio: aggregator: introduce basic configfs interface")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/gpio/gpio-aggregator.c | 94 +++++++++++++++++++++++++---------
 1 file changed, 71 insertions(+), 23 deletions(-)

diff --git a/drivers/gpio/gpio-aggregator.c b/drivers/gpio/gpio-aggregator.c
index 01ee8ed..306384b 100644
--- a/drivers/gpio/gpio-aggregator.c
+++ b/drivers/gpio/gpio-aggregator.c
@@ -69,6 +69,7 @@ struct gpio_aggregator_line {
 	int offset;
 
 	enum gpio_lookup_flags flags;
+	bool depended;
 };
 
 struct gpio_aggregator_pdev_meta {
@@ -1003,11 +1004,28 @@ static void gpio_aggregator_deactivate(struct gpio_aggregator *aggr)
 	fwnode_remove_software_node(swnode);
 }
 
-static void gpio_aggregator_lockup_configfs(struct gpio_aggregator *aggr,
-					    bool lock)
+static void gpio_aggregator_unlock_configfs(struct gpio_aggregator *aggr)
+{
+	struct gpio_aggregator_line *line;
+
+	lockdep_assert_held(&aggr->lock);
+
+	list_for_each_entry(line, &aggr->list_head, entry) {
+		if (line->depended) {
+			configfs_undepend_item_unlocked(&line->group.cg_item);
+			line->depended = false;
+		}
+	}
+}
+
+static int gpio_aggregator_lock_configfs(struct gpio_aggregator *aggr)
 {
 	struct configfs_subsystem *subsys = aggr->group.cg_subsys;
 	struct gpio_aggregator_line *line;
+	int ret;
+
+	lockdep_assert_held(&subsys->su_mutex);
+	lockdep_assert_held(&aggr->lock);
 
 	/*
 	 * The device only needs to depend on leaf lines. This is
@@ -1015,13 +1033,27 @@ static void gpio_aggregator_lockup_configfs(struct gpio_aggregator *aggr,
 	 * instantiated, alive device depends on.
 	 */
 	list_for_each_entry(line, &aggr->list_head, entry) {
-		if (lock)
-			configfs_depend_item_unlocked(
-					subsys, &line->group.cg_item);
-		else
-			configfs_undepend_item_unlocked(
-					&line->group.cg_item);
+		if (!line->group.cg_item.ci_group) {
+			ret = -EBUSY;
+			goto err_unlock;
+		}
+
+		ret = configfs_depend_item_unlocked(subsys,
+						    &line->group.cg_item);
+		if (ret) {
+			if (ret == -ENOENT)
+				ret = -EBUSY;
+			goto err_unlock;
+		}
+
+		line->depended = true;
 	}
+
+	return 0;
+
+err_unlock:
+	gpio_aggregator_unlock_configfs(aggr);
+	return ret;
 }
 
 static ssize_t
@@ -1185,6 +1217,7 @@ gpio_aggregator_device_live_store(struct config_item *item, const char *page,
 				  size_t count)
 {
 	struct gpio_aggregator *aggr = to_gpio_aggregator(item);
+	struct configfs_subsystem *subsys = aggr->group.cg_subsys;
 	int ret = 0;
 	bool live;
 
@@ -1195,26 +1228,41 @@ gpio_aggregator_device_live_store(struct config_item *item, const char *page,
 	if (!try_module_get(THIS_MODULE))
 		return -ENOENT;
 
-	if (live && !aggr->init_via_sysfs)
-		gpio_aggregator_lockup_configfs(aggr, true);
-
-	scoped_guard(mutex, &aggr->lock) {
+	if (live && !aggr->init_via_sysfs) {
+		mutex_lock(&subsys->su_mutex);
+		mutex_lock(&aggr->lock);
 		if (gpio_aggregator_is_activating(aggr) ||
-		    (live == gpio_aggregator_is_active(aggr)))
+		    gpio_aggregator_is_active(aggr)) {
 			ret = -EPERM;
-		else if (live)
+			mutex_unlock(&aggr->lock);
+			mutex_unlock(&subsys->su_mutex);
+			goto out_put;
+		}
+
+		ret = gpio_aggregator_lock_configfs(aggr);
+		mutex_unlock(&subsys->su_mutex);
+		if (!ret) {
 			ret = gpio_aggregator_activate(aggr);
-		else
-			gpio_aggregator_deactivate(aggr);
+			if (ret)
+				gpio_aggregator_unlock_configfs(aggr);
+		}
+		mutex_unlock(&aggr->lock);
+	} else {
+		scoped_guard(mutex, &aggr->lock) {
+			if (gpio_aggregator_is_activating(aggr) ||
+			    live == gpio_aggregator_is_active(aggr)) {
+				ret = -EPERM;
+			} else if (live) {
+				ret = gpio_aggregator_activate(aggr);
+			} else {
+				gpio_aggregator_deactivate(aggr);
+				if (!aggr->init_via_sysfs)
+					gpio_aggregator_unlock_configfs(aggr);
+			}
+		}
 	}
 
-	/*
-	 * Undepend is required only if device disablement (live == 0)
-	 * succeeds or if device enablement (live == 1) fails.
-	 */
-	if (live == !!ret && !aggr->init_via_sysfs)
-		gpio_aggregator_lockup_configfs(aggr, false);
-
+out_put:
 	module_put(THIS_MODULE);
 
 	return ret ?: count;
-- 
2.43.0


