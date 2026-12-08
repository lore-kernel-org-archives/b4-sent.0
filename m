From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v2 0/2] clk: Skip parent enable when reparenting unprepared
 orphan clocks
Date: Tue, 08 Dec 2026 22:35:13 +0100
Message-Id: <20261208-clk-orphan-reparent-unprepared-v2-0-d961c19c6cca@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABF4GGsC/42OQQ6CMBREr0L+2m9oi5i48h6GRVs+8BVb0gLRE
 O5ugQu4m5eZzMwCkQJThFu2QKCZI3uXQJ4ysJ12LSHXiUHmshQyL9H2L/RhSB4GGnQgN+LkhkP
 XqIyQtVJlcTUKUkkyGv7sA4/q4DiZJ9lxa90SHcfRh+/+YBZb7u+xWaDAxlwKIkFa2vzevjX3Z
 +vfUK3r+gNvs4lu3gAAAA==
X-Change-ID: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, linux-clk@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796765714; l=1765;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=9tA2mQp23AdTM3tQIKMsCTy5nLBzgz7QX6xBQ58oyUE=;
 b=e6xyCSnEUDb2l7oLhVVcSX6Q7UMxFTKg10KmNAelOlVFL9AQ04C5kBi0Ahp21mmK4WlEvVCY0
 oVBSofRociHBW0FAy1z26PGEgKPmZxgwc20U11vkcyk+JoFHYAWPYku
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an orphan clock with prepare_count == 0 carries CLK_OPS_PARENT_ENABLE,
clk_core_reparent_orphans_nolock() currently calls __clk_set_parent_before()
and __clk_set_parent_after(), transiently preparing and enabling the newly
registered parent even though ops->set_parent() is not called and no count
needs migration.

Patch 1/2 skips __clk_set_parent_before()/_after() for unprepared orphans
and reparents directly under clk_enable_lock(). Patch 2/2 adds KUnit tests
in drivers/clk/clk_test.c covering unprepared, prepared-only, and
prepared+enabled CLK_OPS_PARENT_ENABLE orphans.

Verified on Qualcomm SM8750 (OnePlus Pad 3) and with
./tools/testing/kunit/kunit.py run --kunitconfig=drivers/clk/.kunitconfig
(154 tests: 150 passed, 4 skipped, 0 failed).

Tooling note: patch formatting, KUnit test drafting, and upstream linux-next
verification were assisted by Antigravity (Gemini 4 Neon).

---
Changes in v2:
- Add a comment on the if/else in clk_core_reparent_orphans_nolock().
  (Brian Masney)
- Add a separate KUnit test patch (clk-orphan-parent-enable-test).
  (Brian Masney)
- Link to v1: https://patch.msgid.link/20261206-clk-orphan-reparent-unprepared-v1-1-fb54ee1ea2c0@gmail.com

---
Lorenzo Golluscio (2):
      clk: Skip parent enable when reparenting unprepared orphan clocks
      clk: tests: Add orphan reparenting tests for CLK_OPS_PARENT_ENABLE

 drivers/clk/clk.c      |  24 +++--
 drivers/clk/clk_test.c | 239 +++++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 254 insertions(+), 9 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

