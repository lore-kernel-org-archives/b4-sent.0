From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v8 0/6] drm/msm/dsi: reparent the DISPCC link clocks at
 runtime
Date: Mon, 14 Dec 2026 09:21:01 +0800
Message-Id: <20261214-rcg-v7-v8-0-a404ce074255@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/2XMuw6DIBQA0F8hd+Y2PIw8Jv+jcQBBZag00JA2h
 n9v6tr1DOeEGkuKFSw5ocSWasoHWKIpgWV3xxYxBbAEBBMjF3zAsmzYFAbBpedKGzU4oASeJa7
 pfUX3mRLYU33l8rnepn76VzSFDL2JzEntgl/NxEd5W/ID5t77FwxWEQOaAAAA
X-Change-ID: 20261214-rcg-v7-d213b178974a
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797211264; l=3805;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=aVn97eMw1YxYn2G9/HVNF5waG6N+dHxupWI4G1+mzJ4=;
 b=pwiTOn94OPllYKTmtetwHPUSxJpMpgozSHckzwewIMrC0VJW0uxNcOVasc4NK81JHaLNsPy7z
 UHRRa9uaQibD13Sxr+BNK9TxLTTrSLD+XKOTQ45Nym7sAKBOgT7phG/
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DISPCC byte and pixel RCGs are reparented to the DSI PHY PLLs at
runtime instead of through assigned-clock-parents, which are applied at
probe time while the PLLs are not running.

Patches 1 and 2 fix the clock core so that the reparenting code and the
late init pass do not touch a PLL that has not been powered up.  Patch 3
allows the additional clocks in the dsi-controller binding.  Patch 4
marks the RCGs with CLK_OPS_PARENT_ENABLE, so the clock framework changes
the PLL rate while the PLL is stopped and enables it only around the RCG
update.  Patch 5 moves the reparenting into the DSI driver, after the PHY
has been enabled.  Patch 6 drops assigned-clock-parents from the DTS and
passes the PLL and RCG clocks to the DSI hosts; a bonded slave takes the
master PHY PLL clocks.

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
Yong Zhang (6):
      clk: skip used clocks before enabling their parents
      clk: don't enable parents when reparenting an orphan clock
      dt-bindings: display/msm: dsi-controller: allow runtime reparenting
      clk: qcom: dispcc-sm8550: enable byte/pixel RCG parents
      drm/msm/dsi: reparent the DISPCC link clocks at runtime
      arm64: dts: qcom: reparent the DSI link clocks at runtime

 .../bindings/display/msm/dsi-controller-main.yaml  |  45 ++++++++-
 arch/arm64/boot/dts/qcom/sar2130p.dtsi             |  32 ++++---
 arch/arm64/boot/dts/qcom/sm8550.dtsi               |  32 ++++---
 .../boot/dts/qcom/sm8650-ayaneo-pocket-s2.dts      |  15 ++-
 arch/arm64/boot/dts/qcom/sm8650.dtsi               |  32 ++++---
 drivers/clk/clk.c                                  |  80 +++++++++++-----
 drivers/clk/qcom/dispcc-sm8550.c                   |   8 +-
 drivers/gpu/drm/msm/dsi/dsi.h                      |   1 -
 drivers/gpu/drm/msm/dsi/dsi_cfg.c                  |   2 +-
 drivers/gpu/drm/msm/dsi/dsi_host.c                 | 101 +++++++++++++--------
 10 files changed, 237 insertions(+), 111 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-rcg-v7-d213b178974a

Best regards,
-- 
Yong Zhang <zy349931@163.com>

