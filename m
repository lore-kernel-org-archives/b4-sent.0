From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v7 0/6] drm/msm/dsi: reparent the DISPCC link clocks at
 runtime
Date: Mon, 14 Dec 2026 08:49:51 +0800
Message-Id: <20261214-rcg-v7-v7-0-b9e0a38adbf9@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf62QJlleJVpYTTUbCwUJorsHv
 QO8B4WzcEGgB5mrFDkTAnlFWI6YdtayIhBsYztjjdN52XX1erWmnY3vB+8iFOHKvMn9R+P0vh9
 Yc9+xWAAAAA==
X-Change-ID: 20261214-rcg-v7-d213b178974a
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209393; l=3554;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=qzKpRZrpuMWcl9aa4SX1Hw5Nr6WXMpdDN0Td5LRox1Y=;
 b=ELQRUdvZ2QkywW2IV4/9q2hjP8GsPR8bT2QJZHxrec2+eZZ4i+KhxXUOruXisZG3ryCIMffRB
 8dWIk+oRELzDEOUFQEOJDKal7U70eAhlLn8IT/NFCdHzGHkGPVwxaa8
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

Tested on the Xiaomi Pad 6S Pro (sm8550): the display and its clock tree
work, and no RCG update or PLL lock failure is logged.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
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
 drivers/clk/qcom/dispcc-sm8550.c                   |  12 ++-
 drivers/gpu/drm/msm/dsi/dsi.h                      |   1 -
 drivers/gpu/drm/msm/dsi/dsi_cfg.c                  |   2 +-
 drivers/gpu/drm/msm/dsi/dsi_host.c                 | 101 +++++++++++++--------
 ...03a-clk-core-skip-parent-enable-when-off.msg.en |  19 ++++
 ...-core-skip-parent-enable-for-used-clocks.msg.en |  15 +++
 rcg7/0003c-drm-msm-dsi-reparent-after-phy.msg.en   |  25 +++++
 ...-arm64-dts-qcom-drop-dsi-assigned-clocks.msg.en |  20 ++++
 ...ndings-msm-dsi-allow-runtime-reparenting.msg.en |  14 +++
 ...0003f-clk-qcom-dispcc-enable-rcg-parents.msg.en |  18 ++++
 send-apr-v7.sh                                     |  12 +++
 send-rcg-v6.sh                                     |  18 ++++
 18 files changed, 382 insertions(+), 111 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-rcg-v7-d213b178974a

Best regards,
-- 
Yong Zhang <zy349931@163.com>

