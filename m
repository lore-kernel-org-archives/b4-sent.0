From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v13 0/3] drm/msm/dsi: reparent the DISPCC link clocks at
 runtime
Date: Mon, 14 Dec 2026 16:03:47 +0800
Message-Id: <20261214-rcg-v7-v13-0-be20967942fe@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XPy2rDMBCF4VcRWnvKjC4ey6u+R+lC1kwSLRoXu
 ZiW4HcvyaYkdbYHvh/OxS7aqi52NBfbdK1Lnc92NOQ7Y8spn48KVexorEPXk6MArRxhZRBHfiI
 eEodsO2M/mx7q96309t4Ze6rL19x+buGVr+u/xMqAMCXF7Ics0yG9Uu9fyvxhr4F12EcDIOSAo
 ShycDHeo7SPEiAEnzGocBmI7hHhviIEBHaqMQlKLI+MnjACBBHtJTKzl4df5J4wBwiOoihFDql
 Mf2zbtl83fuTWqgEAAA==
X-Change-ID: 20261214-rcg-v7-d213b178974a
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797235429; l=5989;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=UN8u4ViiG6UGCTvSIMTawZdUzNAzUTUbsEMbNEgj6VM=;
 b=yW5y84BNaGM1cPoqTycAB+Spk3q7TB0g6QWdCGWId3OSiRwP0xl9LHlV7P1aMLxhgI6be6yan
 DuqQRjd9NO3BFYTvU5jdKcF5kidOLqWOZgDK3wj7q4NCFnVc6j5B2q/
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DISPCC byte and pixel RCGs are reparented to the DSI PHY PLLs at
runtime instead of through assigned-clock-parents, which are applied at
probe time while the PLLs are not running.

Patch 1 allows the additional clocks in the dsi-controller binding.
Patch 2 cleans up the DSI PHY PLL when its lock fails.  Patch 3 moves
the reparenting into the DSI driver, after the PHY has been enabled:
the driver prepares the PLLs around the mux update and the rate changes
and drops the reference afterwards, and the later link clock enable
takes its own reference.  The clocks are fetched optionally, so the
driver is backward compatible with the current DTBs and does not change
their behaviour.

The DTS conversion that drops assigned-clock-parents and passes the PLL
and RCG clocks to the DSI hosts is not part of this series.  It is an
incompatible DT change and will be sent to the Qualcomm SoC tree
separately, once this series is in mainline (or in linux-next on an
immutable tag), as required by maintainer-soc.rst.

The driver change can be merged on its own: with the current DTBs the
optional clocks are absent and nothing changes.  The DTS conversion that
makes use of it follows separately, and the new DT needs a kernel with
the runtime reparenting.

Design note: the driver prepares the PLLs before the rates are applied,
so a rate change reprograms the VCO while it is running.  The
alternative, CLK_OPS_PARENT_ENABLE on the RCGs, avoids that but makes
the probe-time assigned-clock-parents prepare an unpowered PLL and opens
a prepare_lock/mdss runtime PM lock order; that is two High findings
traded for this one.  The current shape is kept deliberately, and the
choice is left to the maintainers.

Unless a new code-level issue is reported, this is the final revision
of the series.  The remaining findings describe structural trade-offs,
documented above for the maintainers to judge.

Tested on the Xiaomi Pad 6S Pro (sm8550): the display and its clock tree
work, and no RCG update or PLL lock failure is logged.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
Changes in v13:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v12: https://lore.kernel.org/r/20261214-rcg-v7-v12-0-215de15749cb@163.com

Changes in v13:
- Split the DTS conversion out of the series.  The driver is backward
  compatible (optional clocks) and does not change the current DTBs; the
  DTS patch will follow once this series is merged, as an incompatible
  DT change.
- Link to v12: https://lore.kernel.org/r/20261214-rcg-v7-v12-0-215de15749cb@163.com

Changes in v12:
- Use the driver-managed PLL prepare instead of CLK_OPS_PARENT_ENABLE:
  the two probe-time High findings go away, at the cost of programming
  the PLL while it is prepared.
- Drop the clock core workarounds and the DISPCC flag patch; the series
  is now the binding, the PHY cleanup, the DSI driver and the DTS.
- Link to v11: https://lore.kernel.org/r/20261214-rcg-v7-v11-0-dde6d57773d9@163.com
Changes in v11:
- Do not abort clk_change_rate() when the parent cannot be enabled: the
  PRE_RATE_CHANGE notifications are already out, so keep the rate walk
  and the POST_RATE_CHANGE notifications paired; only clk_set_parent()
  returns the enable error.
- Link to v10: https://lore.kernel.org/r/20261214-rcg-v7-v10-0-72ee59d0d5c1@163.com

Changes in v10:
- Propagate a parent prepare failure from __clk_set_parent_before() and
  abort before changing the topology, instead of running the mux op with
  the parents disabled.
- Simplify the parents_enabled handling and only enable parents when a
  hardware op will run.
- Add Fixes tags to the PHY cleanup.
- Link to v9: https://lore.kernel.org/r/20261214-rcg-v7-v9-0-43a04ed7c811@163.com

Changes in v9:
- Balance the parent enable and disable in clk_set_parent() when a
  parent cannot be prepared, so the failure does not warn about an
  unbalanced refcount.
- Clean up the DSI PHY PLL when vco_prepare() fails to lock, instead of
  leaving the bias reference and the PLL control bit behind.
- Link to v8: https://lore.kernel.org/r/20261214-rcg-v7-v8-0-a404ce074255@163.com

Changes in v8:
- Drop the local patch-management files that were accidentally included
  in the first patch of v7.
- Drop CLK_IGNORE_UNUSED from the four RCGs; it has no effect after the
  clock core change and does not protect the parent PLLs.
- Do not enable the parents when clk_core_set_parent_nolock() orphans a
  clock with a NULL parent, as happens during clk_unregister().
- Link to v7: https://lore.kernel.org/r/20261214-rcg-v7-v7-0-b9e0a38adbf9@163.com

Changes in v7:
- Restore CLK_OPS_PARENT_ENABLE on the four DISPCC RCGs and drop the
  explicit PLL prepare from the DSI driver.  Keeping the PLLs enabled
  across the rate updates reprogrammed a running VCO; the clock
  framework now changes the parent rate while the PLL is stopped and
  enables it only around the RCG update.
- Fold the dsi-controller binding update and the two clock core fixes
  into the series.
- Link to v6: https://lore.kernel.org/r/20261214-rcg-v6-v6-0-7e9915cdddea@163.com

---
Yong Zhang (3):
      dt-bindings: display/msm: dsi-controller: allow runtime reparenting
      drm/msm/dsi/phy: clean up the PLL when vco_prepare fails
      drm/msm/dsi: reparent the DISPCC link clocks at runtime

 .../bindings/display/msm/dsi-controller-main.yaml  |  45 ++++++-
 drivers/gpu/drm/msm/dsi/dsi.h                      |   1 -
 drivers/gpu/drm/msm/dsi/dsi_cfg.c                  |   2 +-
 drivers/gpu/drm/msm/dsi/dsi_host.c                 | 134 ++++++++++++++-------
 drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c          |   4 +
 5 files changed, 136 insertions(+), 50 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-rcg-v7-d213b178974a

Best regards,
-- 
Yong Zhang <zy349931@163.com>

