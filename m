From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 13 Dec 2026 02:13:46 +0100
Subject: [PATCH v4 1/2] clk: Migrate orphan counts directly when
 reparenting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-clk-orphan-reparent-unprepared-v4-1-da71f7f604e7@gmail.com>
References: <20261213-clk-orphan-reparent-unprepared-v4-0-da71f7f604e7@gmail.com>
In-Reply-To: <20261213-clk-orphan-reparent-unprepared-v4-0-da71f7f604e7@gmail.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, Jerome Brunet <jbrunet@baylibre.com>, 
 linux-clk@vger.kernel.org, Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797124425; l=2825;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=9qr8xb1dMFWuaPrvwarGKDqITxwvwyMGHD1qN/Kioec=;
 b=j+UxawZBw8YQkzZ0o06Sm/wqqFlyGHcW1ThQQkNEQRei2Es+0HuqceGWJbUZfSh0lnOd0SW0m
 XYpWDolR1pSC0RMMTOMUI1/cvAkJastjWTuSO01RAJtYMaST5fPLHfe
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
reverted commit f8f8f1d04494 ("clk: Don't touch hardware when reparenting
during registration") so prepared or critical orphans migrate their
prepare and enable counts to newly registered parents via
__clk_set_parent_before() and __clk_set_parent_after().

Those helpers are designed for hardware parent switches: keeping an old
parent running, holding the clock across ops->set_parent(), and handling
CLK_OPS_PARENT_ENABLE. None of that applies in
clk_core_reparent_orphans_nolock(), where old_parent is NULL and no
clk_ops are called on the orphan. Calling them needlessly prepares and
enables the newly registered parent for unprepared CLK_OPS_PARENT_ENABLE
orphans (and transiently enables it for prepared-only orphans), toggling
hardware state on bootloader-active or unpowered parents during probe.

Stop calling __clk_set_parent_before() and __clk_set_parent_after() when
reparenting orphans. Prepare the new parent if orphan->prepare_count is
non-zero, then enable it if orphan->enable_count is non-zero and call
clk_reparent() under clk_enable_lock().

Fixes: 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
Suggested-by: Jerome Brunet <jbrunet@baylibre.com>
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/clk/clk.c | 25 ++++++++++++++++---------
 1 file changed, 16 insertions(+), 9 deletions(-)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 4f6396725..da3f72588 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -3949,16 +3949,23 @@ static void clk_core_reparent_orphans_nolock(void)
 	hlist_for_each_entry_safe(orphan, tmp2, &clk_orphan_list, child_node) {
 		struct clk_core *parent = __clk_init_parent(orphan);
 
-		/*
-		 * We need to use __clk_set_parent_before() and _after() to
-		 * properly migrate any prepare/enable count of the orphan
-		 * clock. This is important for CLK_IS_CRITICAL clocks, which
-		 * are enabled during init but might not have a parent yet.
-		 */
 		if (parent) {
-			/* update the clk tree topology */
-			__clk_set_parent_before(orphan, parent);
-			__clk_set_parent_after(orphan, parent, NULL);
+			unsigned long flags;
+
+			/*
+			 * No hardware parent switch happens here (old_parent
+			 * is NULL and ops->set_parent() is not called), so
+			 * migrate prepare/enable counts directly instead of
+			 * using __clk_set_parent_before()/_after().
+			 */
+			if (orphan->prepare_count)
+				clk_core_prepare(parent);
+
+			flags = clk_enable_lock();
+			if (orphan->enable_count)
+				clk_core_enable(parent);
+			clk_reparent(orphan, parent);
+			clk_enable_unlock(flags);
 			__clk_recalc_accuracies(orphan);
 			__clk_recalc_rates(orphan, true, 0);
 

-- 
2.56.1

