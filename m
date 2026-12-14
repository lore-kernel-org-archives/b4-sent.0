From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 10:47:27 +0800
Subject: [PATCH v9 2/7] clk: don't enable parents when reparenting an
 orphan clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-rcg-v7-v9-2-43a04ed7c811@163.com>
References: <20261214-rcg-v7-v9-0-43a04ed7c811@163.com>
In-Reply-To: <20261214-rcg-v7-v9-0-43a04ed7c811@163.com>
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216448; l=6034;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=IC5IBRUpl0ASuTpJDNi+QJ+rEYAHNO54koHwkVmw8o0=;
 b=uqxZRnLnUHTDY8l7M/O5JR1uuXLt4vCGHG59zx5s4EJ/4Drb6GBkiY396RrAT5wC/O8Lynnal
 mZ1fEHUf46YCnQvOC1a1o05APFDZZaWvRXkj22C3dq9IU+gd4HA2wrI
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_core_reparent_orphans_nolock() uses __clk_set_parent_before() and
__clk_set_parent_after() to migrate the prepare and enable counts of an
orphan clock to its newly found parent.  No clock op runs there, the
hardware mux is not touched, yet the helpers enable and disable the old
and the new parent when CLK_OPS_PARENT_ENABLE is set.

That is unnecessary and can fail: the parent may be a PHY PLL that has
not been initialised yet, so clk_core_prepare_enable() returns an error
and the matching disable then warns about an unbalanced refcount.

Only enable the parents when the mux is really changed and leave the
orphan path to the prepare and enable count migration.  The same applies
when clk_core_set_parent_nolock() orphans a clock by passing a NULL
parent during clk_unregister(): no clock op runs, and the old parent may
be the clock that is being torn down.

If a parent cannot be prepared or enabled, do not disable it again in
__clk_set_parent_after(): the reference was never taken, and the
matching disable would warn about an unbalanced refcount.

Tested on the Xiaomi Pad 6S Pro (sm8550): the DSI PHY PLL is no longer
prepared during the orphan reparent.

Fixes: 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
Signed-off-by: Yong Zhang <zy349931@163.com>
---
 drivers/clk/clk.c | 56 +++++++++++++++++++++++++++++++++++++++++--------------
 1 file changed, 42 insertions(+), 14 deletions(-)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 65b554882..162080812 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -2186,7 +2186,9 @@ static void clk_reparent(struct clk_core *core, struct clk_core *new_parent)
 }
 
 static struct clk_core *__clk_set_parent_before(struct clk_core *core,
-					   struct clk_core *parent)
+					   struct clk_core *parent,
+					   bool enable_parents,
+					   bool *parents_enabled)
 {
 	unsigned long flags;
 	struct clk_core *old_parent = core->parent;
@@ -2211,10 +2213,21 @@ static struct clk_core *__clk_set_parent_before(struct clk_core *core,
 	 * See also: Comment for clk_set_parent() below.
 	 */
 
-	/* enable old_parent & parent if CLK_OPS_PARENT_ENABLE is set */
-	if (core->flags & CLK_OPS_PARENT_ENABLE) {
-		clk_core_prepare_enable(old_parent);
-		clk_core_prepare_enable(parent);
+	/*
+	 * Enable old_parent & parent if CLK_OPS_PARENT_ENABLE is set, unless
+	 * only the software topology is updated: no clock op runs in that
+	 * case, and the parents may not be initialised yet.
+	 */
+	*parents_enabled = false;
+	if ((core->flags & CLK_OPS_PARENT_ENABLE) && enable_parents) {
+		if (!clk_core_prepare_enable(old_parent)) {
+			if (!clk_core_prepare_enable(parent)) {
+				*parents_enabled = true;
+			} else {
+				/* Undo the reference we did take. */
+				clk_core_disable_unprepare(old_parent);
+			}
+		}
 	}
 
 	/* migrate prepare count if > 0 */
@@ -2233,7 +2246,9 @@ static struct clk_core *__clk_set_parent_before(struct clk_core *core,
 
 static void __clk_set_parent_after(struct clk_core *core,
 				   struct clk_core *parent,
-				   struct clk_core *old_parent)
+				   struct clk_core *old_parent,
+				   bool enable_parents,
+				   bool parents_enabled)
 {
 	/*
 	 * Finish the migration of prepare state and undo the changes done
@@ -2245,7 +2260,8 @@ static void __clk_set_parent_after(struct clk_core *core,
 	}
 
 	/* re-balance ref counting if CLK_OPS_PARENT_ENABLE is set */
-	if (core->flags & CLK_OPS_PARENT_ENABLE) {
+	if ((core->flags & CLK_OPS_PARENT_ENABLE) && enable_parents &&
+	    parents_enabled) {
 		clk_core_disable_unprepare(parent);
 		clk_core_disable_unprepare(old_parent);
 	}
@@ -2257,8 +2273,10 @@ static int __clk_set_parent(struct clk_core *core, struct clk_core *parent,
 	unsigned long flags;
 	int ret = 0;
 	struct clk_core *old_parent;
+	bool parents_enabled;
 
-	old_parent = __clk_set_parent_before(core, parent);
+	old_parent = __clk_set_parent_before(core, parent, parent != NULL,
+					     &parents_enabled);
 
 	trace_clk_set_parent(core, parent);
 
@@ -2273,12 +2291,14 @@ static int __clk_set_parent(struct clk_core *core, struct clk_core *parent,
 		clk_reparent(core, old_parent);
 		clk_enable_unlock(flags);
 
-		__clk_set_parent_after(core, old_parent, parent);
+		__clk_set_parent_after(core, old_parent, parent, parent != NULL,
+				       parents_enabled);
 
 		return ret;
 	}
 
-	__clk_set_parent_after(core, parent, old_parent);
+	__clk_set_parent_after(core, parent, old_parent, parent != NULL,
+			       parents_enabled);
 
 	return 0;
 }
@@ -2505,7 +2525,10 @@ static void clk_change_rate(struct clk_core *core)
 	}
 
 	if (core->new_parent && core->new_parent != core->parent) {
-		old_parent = __clk_set_parent_before(core, core->new_parent);
+		bool parents_enabled;
+
+		old_parent = __clk_set_parent_before(core, core->new_parent,
+						     true, &parents_enabled);
 		trace_clk_set_parent(core, core->new_parent);
 
 		if (core->ops->set_rate_and_parent) {
@@ -2518,7 +2541,8 @@ static void clk_change_rate(struct clk_core *core)
 		}
 
 		trace_clk_set_parent_complete(core, core->new_parent);
-		__clk_set_parent_after(core, core->new_parent, old_parent);
+		__clk_set_parent_after(core, core->new_parent, old_parent,
+				       true, parents_enabled);
 	}
 
 	if (core->flags & CLK_OPS_PARENT_ENABLE)
@@ -3979,9 +4003,13 @@ static void clk_core_reparent_orphans_nolock(void)
 		 * are enabled during init but might not have a parent yet.
 		 */
 		if (parent) {
+			bool parents_enabled;
+
 			/* update the clk tree topology */
-			__clk_set_parent_before(orphan, parent);
-			__clk_set_parent_after(orphan, parent, NULL);
+			__clk_set_parent_before(orphan, parent, false,
+						&parents_enabled);
+			__clk_set_parent_after(orphan, parent, NULL, false,
+					       parents_enabled);
 			__clk_recalc_accuracies(orphan);
 			__clk_recalc_rates(orphan, true, 0);
 

-- 
2.56.1

