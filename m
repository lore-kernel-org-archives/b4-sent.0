From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v4 0/2] clk: Migrate orphan counts directly when
 reparenting
Date: Sun, 13 Dec 2026 02:13:45 +0100
Message-Id: <20261213-clk-orphan-reparent-unprepared-v4-0-da71f7f604e7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEnxHWsC/43Ou27DMAwF0F8JNIeFSLnKY+p/FBkkik6Uh21Ij
 pEi8L9XjhejS7rxgsS5fKosKUpW+9VTJRlijm1TQrVeKT655igQQ8mKNFkkbYGvF2hTV3aQpHN
 Jmh7uTTfPAYxHCsbYauONKkhZ1PHxKvg+zDnf/Vm4n9Tp4hRz36af1wcDTnf/LhsQEGr/WYmgO
 GL9dby5eP3g9qamsoGW3PYtR6Ah7Cwy7tgyu7+cWXCo33KmcBR4I16TIcIlN47jL270+Id8AQA
 A
X-Change-ID: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, Jerome Brunet <jbrunet@baylibre.com>, 
 linux-clk@vger.kernel.org, Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797124425; l=2859;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=8iP5XdunraJRwbgf+P8tTSiYKe7e4QMmLNSi78TstCM=;
 b=c/13ngld2WLR7Hfzf+OkgeVZKYNnQ40x8gRcM9m1WGUvXqpF2RqMexAnmzzoW0HC1R6ryf8f2
 nDR7/JbmBNiBYlLCVjNEJcMK4ULB6K4dC0keiQRRT5P7V7RXu7FjOAv
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_core_reparent_orphans_nolock() currently uses __clk_set_parent_before()
and __clk_set_parent_after(), which are built for hardware parent switches
(keeping an old parent running, holding the clock across ops->set_parent(),
and handling CLK_OPS_PARENT_ENABLE). None of that applies when reparenting
an orphan whose old_parent is NULL and where no clk_ops run on the orphan;
calling those helpers needlessly prepares and enables the newly registered
parent for unprepared CLK_OPS_PARENT_ENABLE orphans and transiently enables
it for prepared-only orphans.

Patch 1/2 replaces the __clk_set_parent_before()/_after() calls with direct
prepare/enable count migration and clk_reparent() under clk_enable_lock().
Patch 2/2 adds KUnit tests in drivers/clk/clk_test.c covering unprepared,
prepared-only, and prepared+enabled CLK_OPS_PARENT_ENABLE orphans.

Verified on Qualcomm SM8750 (OnePlus Pad 3) and with
./tools/testing/kunit/kunit.py run --kunitconfig=drivers/clk/.kunitconfig
(154 tests: 150 passed, 4 skipped, 0 failed).

Tooling note: patch formatting, KUnit test drafting, and upstream linux-next
verification were assisted by Antigravity (Gemini 4 Neon).

---
Changes in v4:
- Drop __clk_set_parent_before()/_after() from
  clk_core_reparent_orphans_nolock() and migrate prepare/enable counts
  directly with clk_core_prepare(), clk_core_enable(), and clk_reparent().
  (Jerome Brunet)
- Drop Brian Masney's Reviewed-by on patch 1/2 due to the rework.
- Update the prepared-only KUnit test to expect zero parent enable/disable
  calls, and use a KUnit cleanup action for clk_disable_unprepare().
- Link to v3: https://patch.msgid.link/20261210-clk-orphan-reparent-unprepared-v3-0-2dc7eb023221@gmail.com

Changes in v3:
- Rename the callback counters to *_calls, use a KUnit cleanup action
  for clk_unprepare(), and expect one enable and one disable call.
  (Brian Masney)
- Link to v2: https://patch.msgid.link/20261208-clk-orphan-reparent-unprepared-v2-0-d961c19c6cca@gmail.com

Changes in v2:
- Add a comment on the if/else in clk_core_reparent_orphans_nolock().
  (Brian Masney)
- Add a separate KUnit test patch (clk-orphan-parent-enable-test).
  (Brian Masney)
- Link to v1: https://patch.msgid.link/20261206-clk-orphan-reparent-unprepared-v1-1-fb54ee1ea2c0@gmail.com

---
Lorenzo Golluscio (2):
      clk: Migrate orphan counts directly when reparenting
      clk: tests: Add orphan reparenting tests for CLK_OPS_PARENT_ENABLE

 drivers/clk/clk.c      |  25 +++--
 drivers/clk/clk_test.c | 242 +++++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 258 insertions(+), 9 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

