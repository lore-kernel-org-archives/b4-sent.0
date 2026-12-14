From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v11 0/7] drm/msm/dsi: reparent the DISPCC link clocks at
 runtime
Date: Mon, 14 Dec 2026 14:34:07 +0800
Message-Id: <20261214-rcg-v7-v11-0-dde6d57773d9@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/23MQQ7CIBBA0auQWXfMDKUCXXkP44LCqCy0hhqia
 Xp3oyuN3f7k/RkmKVkm6NUMRWqe8niFXjE3CuI5XE+COUGvQJPesmaDJZ6wWkya24Gt89YEaBT
 cihzz43PaHxoF5zzdx/L8jKt9179FtUg4eKHQupCGo9/xtt3E8QLvQXXryCFhMGSikDW6636RX
 0ceCU0byEiy0TH/IqZ1xYSEVot0PlHq4hdbluUFbtAe2zwBAAA=
X-Change-ID: 20261214-rcg-v7-d213b178974a
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230050; l=5193;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=eonSYFo4ZmQbx1MKYSAsMXo5xk9EIEd84wWJWwelaoo=;
 b=OX3F8vuhz0gKtuepA5Ah8Y41u7aM9+Tjkr5fgadZUGOcGflZgSI7c2BRL3DKMI/j5We0Yrtl9
 145Re5EB5fVClefSI8hWxw/4ERSNP841CrQ4KHRU3LFjaG9qAVwYFkS
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DISPCC byte and pixel RCGs are reparented to the DSI PHY PLLs at
runtime instead of through assigned-clock-parents, which are applied at
probe time while the PLLs are not running.

Patches 1 and 2 fix the clock core so that the reparenting code and the
late init pass do not touch a PLL that has not been powered up, and so
that a parent that failed to enable is not disabled again.  Patch 3
cleans up the PLL when its lock fails.  Patch 4 allows the additional
clocks in the dsi-controller binding.  Patch 5 marks the RCGs with
CLK_OPS_PARENT_ENABLE, so the clock framework changes the PLL rate while
the PLL is stopped and enables it only around the RCG update.  Patch 6
moves the reparenting into the DSI driver, after the PHY has been
enabled.  Patch 7 drops assigned-clock-parents from the DTS and passes
the PLL and RCG clocks to the DSI hosts; a bonded slave takes the master
PHY PLL clocks.

The series has to be applied together: the DTS change needs the driver
and the clock flags, and the flags need the clock core fixes.  The new DT
also needs a kernel with the runtime reparenting; the DTB and the kernel
are shipped together.

With the new device trees the RCGs are reparented and reprogrammed only
from dsi_link_clk_set_rate_6g(), after the PHY has been enabled, so the
parent prepare runs against an already active PHY.  Orphaning the clocks
during clk_unregister() no longer prepares the old parent either.

Tested on the Xiaomi Pad 6S Pro (sm8550): the display and its clock tree
work, and no RCG update or PLL lock failure is logged.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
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
Yong Zhang (7):
      clk: skip used clocks before enabling their parents
      clk: don't enable parents when reparenting an orphan clock
      drm/msm/dsi/phy: clean up the PLL when vco_prepare fails
      dt-bindings: display/msm: dsi-controller: allow runtime reparenting
      clk: qcom: dispcc-sm8550: enable byte/pixel RCG parents
      drm/msm/dsi: reparent the DISPCC link clocks at runtime
      arm64: dts: qcom: reparent the DSI link clocks at runtime

 .../bindings/display/msm/dsi-controller-main.yaml  |  45 ++++++-
 arch/arm64/boot/dts/qcom/sar2130p.dtsi             |  32 +++--
 arch/arm64/boot/dts/qcom/sm8550.dtsi               |  32 +++--
 .../boot/dts/qcom/sm8650-ayaneo-pocket-s2.dts      |  15 ++-
 arch/arm64/boot/dts/qcom/sm8650.dtsi               |  32 +++--
 drivers/clk/clk.c                                  | 129 ++++++++++++++++-----
 drivers/clk/qcom/dispcc-sm8550.c                   |   8 +-
 drivers/gpu/drm/msm/dsi/dsi.h                      |   1 -
 drivers/gpu/drm/msm/dsi/dsi_cfg.c                  |   2 +-
 drivers/gpu/drm/msm/dsi/dsi_host.c                 | 101 +++++++++-------
 drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c          |   4 +
 11 files changed, 285 insertions(+), 116 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-rcg-v7-d213b178974a

Best regards,
-- 
Yong Zhang <zy349931@163.com>

