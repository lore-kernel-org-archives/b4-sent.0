From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 20:32:52 +0100
Subject: [PATCH] clk: Skip parent enable when reparenting unprepared orphan
 clocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-clk-orphan-reparent-unprepared-v1-1-fb54ee1ea2c0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGO4FWsC/yWNQQqDMBBFryKz7oBJSoRepXRhkmk7tsQwURHEu
 zutu/948P4GlYSpwq3ZQGjhymNWMJcG4rvPL0JOymBb641tPcbvB0cp6lCo9EJ5wjmXcyd0wdj
 knL92wYFGVDx5/R/cHyfXOQwUp18V9v0Aq4pvrYIAAAA=
X-Change-ID: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-clk@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585575; l=2672;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=ucy6HJNZYCZCDakr6W+MraidwvbZ0XJG6/ct3gepN+k=;
 b=z36DCuvj/iFUhxvxaA0TGQVPRftFNcK9/de3JVXrLlI7czqIXHnZP945JAfD8tMd8K7EhDMrW
 361ILKHIIvDDJbS0wFBEGXfpH9HdzXJkk6VZ70gpDlHNAsCaeVLvMNK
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
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Verified on Qualcomm SM8750 (OnePlus Pad 3) where unprepared orphan
clocks carrying CLK_OPS_PARENT_ENABLE no longer transiently enable and
disable newly registered parents during clock-controller registration.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).
---
 drivers/clk/clk.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/clk.c b/drivers/clk/clk.c
index 4f6396725..480bec4d7 100644
--- a/drivers/clk/clk.c
+++ b/drivers/clk/clk.c
@@ -3957,8 +3957,15 @@ static void clk_core_reparent_orphans_nolock(void)
 		 */
 		if (parent) {
 			/* update the clk tree topology */
-			__clk_set_parent_before(orphan, parent);
-			__clk_set_parent_after(orphan, parent, NULL);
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
 

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

