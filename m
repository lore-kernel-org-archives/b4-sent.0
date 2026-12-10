From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Thu, 10 Dec 2026 16:14:57 +0100
Subject: [PATCH v3 1/2] clk: Skip parent enable when reparenting unprepared
 orphan clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-clk-orphan-reparent-unprepared-v3-1-2dc7eb023221@gmail.com>
References: <20261210-clk-orphan-reparent-unprepared-v3-0-2dc7eb023221@gmail.com>
In-Reply-To: <20261210-clk-orphan-reparent-unprepared-v3-0-2dc7eb023221@gmail.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, linux-clk@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796915709; l=2829;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=AJaugJFMiTrak4j+0E4hmrMEhWEAvMdGH+XO18Glk9w=;
 b=LNIXoNvVXPKpE6Z4WoZiZaWlY+FPs3n5T9SPXMenHw9xRSWPnGswgQJpcSpxK8KJNYn1kiQjA
 HNscdwYVGgvDGWvxCAK7oBQDoHl097gE9YkchlNVMNjLisQMzE8dUc1
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
reverted commit f8f8f1d04494 ("clk: Don't touch hardware when reparenting
during registration") so prepared or critical orphans migrate their
prepare/enable counts to newly registered parents via
__clk_set_parent_before() and __clk_set_parent_after().

When an orphan clock has prepare_count == 0 and carries
CLK_OPS_PARENT_ENABLE, however, __clk_set_parent_before() still calls
clk_core_prepare_enable(parent) and __clk_set_parent_after() immediately
calls clk_core_disable_unprepare(parent), even though
clk_core_reparent_orphans_nolock() never invokes ops->set_parent() and
has no prepare/enable count to migrate. On platforms where a parent clock
is active from the bootloader (e.g. continuous-splash display paths) or
lives behind an unpowered domain during probe, that redundant enable and
disable cycle needlessly toggles hardware state during registration.

Only call __clk_set_parent_before() and __clk_set_parent_after() when
orphan->prepare_count is non-zero; otherwise update the software tree
directly with clk_reparent() under clk_enable_lock().

Fixes: 99652a469df1 ("clk: migrate the count of orphaned clocks at init")
Reviewed-by: Brian Masney <masneyb@kernel.org>
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/clk/clk.c | 24 +++++++++++++++---------
 1 file changed, 15 insertions(+), 9 deletions(-)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 4f6396725..5add69063 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -3949,16 +3949,22 @@ static void clk_core_reparent_orphans_nolock(void)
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
+			/*
+			 * Migrate prepare/enable counts (e.g. CLK_IS_CRITICAL)
+			 * for prepared orphans. Unprepared orphans reparent
+			 * directly so CLK_OPS_PARENT_ENABLE clocks do not
+			 * transiently toggle the new parent.
+			 */
+			if (orphan->prepare_count) {
+				__clk_set_parent_before(orphan, parent);
+				__clk_set_parent_after(orphan, parent, NULL);
+			} else {
+				unsigned long flags = clk_enable_lock();
+
+				clk_reparent(orphan, parent);
+				clk_enable_unlock(flags);
+			}
 			__clk_recalc_accuracies(orphan);
 			__clk_recalc_rates(orphan, true, 0);
 

-- 
2.56.1

