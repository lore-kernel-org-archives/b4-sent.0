From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Subject: [PATCH v3 0/2] clk: Skip parent enable when reparenting unprepared
 orphan clocks
Date: Thu, 10 Dec 2026 16:14:56 +0100
Message-Id: <20261210-clk-orphan-reparent-unprepared-v3-0-2dc7eb023221@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPDBGmsC/42OQQ6CMBBFr0K6dgxtsYor72FclGGAKhTSAtEQ7
 m6BDTvdzcv/eX8m5skZ8uwaTczRaLxpbQB5iBhW2pYEJg/MRCwUF7ECrF/Qui5k4KjTjmwPg+2
 2OweZcZFLqZJzJlmQhKAw73Xg/tjYD9mTsF+sS6Myvm/dZ/1g5Evv77GRA4ciOyVEnLTA+FY22
 tRHbBu2jI1ir7v81AmIIU8VR56iQtR73TzPXx+tjB4tAQAA
X-Change-ID: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: Brian Masney <masneyb@kernel.org>, linux-clk@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796915709; l=2207;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=aL5rLq5OjIxXDQQce9sxrLHzpMPQmjiOh7S0DIFQHnQ=;
 b=hNxgULGCaC2/l7u7K9uGXglAZfWuC3r/vT34Q2c6ctTU4Ir0qLZ1SXNpNP/o7g4rUQp4r3CBL
 mlFOOBMNeApCKbcXQIIWOtEJM9PRRfynYiPZqetyQTr+CY7bjnW5acX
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

To: Stephen Boyd <sboyd@kernel.org>
To: Brian Masney <bmasney+clk@redhat.com>
To: Jerome Brunet <jbrunet+clk@baylibre.com>
Cc: linux-clk@vger.kernel.org

---
Lorenzo Golluscio (2):
      clk: Skip parent enable when reparenting unprepared orphan clocks
      clk: tests: Add orphan reparenting tests for CLK_OPS_PARENT_ENABLE

 drivers/clk/clk.c      |  24 +++--
 drivers/clk/clk_test.c | 240 +++++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 255 insertions(+), 9 deletions(-)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-clk-orphan-reparent-unprepared-3b12d33647b3

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

