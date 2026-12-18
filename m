From: Cunhao Lu <1579567540@qq.com>
Subject: [PATCH v7 0/7] pmdomain: rockchip: Add RK3572 power domains
Date: Fri, 18 Dec 2026 09:04:29 +0000
Message-Id: <20261218-add-board-ok3572-c-pmdomain-v7-0-716d4a7448d3@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XPTU7DMBAF4KtUXmM0M/5Jwop7IBaOx6YGNW6TE
 oGq3B2nCJpIKCyf9Py98UUMoU9hEA+7i+jDmIaUuxKqu53we9e9BJm4ZEFAFoGUdMyyza5nmd+
 UqUh6eTxwPrjUSYpA7BBVbYMowrEPMX1c9afn7zy8t6/Bn2dybuzTcM7953V+xLn3s0R/LY0oQ
 UILkWvjFIbweDrd+3wQsz7S8v32pSMVqGqYWVNoyOMKUkvIbkNqhoAtalbc0BrSNwhBb0O6QGh
 8rFvjbDDNCjILCOttyBQooosNlv9ppVeQvUEE/0C2QBbAGbKlX/MvNE3TF7i/4iw5AgAA
X-Change-ID: 20261023-add-board-ok3572-c-pmdomain-2f02da11386e
To: Ulf Hansson <ulfh@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Elaine Zhang <zhangqing@rock-chips.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Lina Iyer <lina.iyer@linaro.org>, Kevin Hilman <khilman@baylibre.com>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, linux-pm@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Cunhao Lu <1579567540@qq.com>, Finley Xiao <finley.xiao@rock-chips.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584699; l=6355;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=6Tow0Z9GRJM9jgwslS8Phtc+VqJXN8vrD8bnE9PJFE0=;
 b=5rNFLbi/w/EzQFiXvIsQWiTzDfYZMfy5b+Iry2CHBq5e8qsszAs3QP0VuY9od8eBXWRE6Wjh9
 SSyqLn5KEYaCgBA7vHrSz6JDIBQOpIn8jp+g7ukAPO4Ngv42NEVewgX
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is one of the subsystem submissions for RK3572 support.

This series adds the RK3572 power-controller binding and power IDs,
followed by support for the 13 domains outside the NPU power tree. It
includes system GRF firmware shift-ready checks and genpd startup
protection for boot-enabled IMG, VOP, VOP_PRE and VO.

The RK3572 SoC has eight CPU cores: two Cortex-A73 cores and six
Cortex-A53 cores. It also integrates an Arm Mali-G310V2 MC1 GPU.
The OK3572-C board provides two Gigabit Ethernet ports, three USB3 Type-A
ports, a Type-C dual-role port, eMMC, microSD, and UART.

Testing was performed with Debian 13 minimal and Linux 7.4-rc2 on the
OK3572-C with the FET3572-C module. Shared peripheral tests were run with
the system booted from SD, while eMMC validation covered the complete
boot chain.

Passed functionality:

- SD and eMMC complete the firmware, kernel, and root filesystem
  boot chain.
- UART console works at 1500000 baud.
- SD read/write and data persistence checks pass.
- All eight CPUs start; CPU frequency scaling and hotplug checks pass.
- Both Ethernet ports obtain IPv4 addresses and pass bidirectional file
  transfers.
- All three Type-A ports pass USB2 and USB3 enumeration, data transfers,
  and reconnect persistence checks.
- Type-C host and device modes pass in both plug orientations. Physical
  reconnects correctly select the expected device, host, and device roles
  in sequence.

Stability:

- Repeated cold and software reboots complete on SD and eMMC without
  data integrity failures or power-domain transition failures.
- A combined CPU, memory, network, SD, and USB3 stress test completes
  without a crash, lockup, CPU offline event, or thermal shutdown.
- Ethernet error and drop counters do not increase during bidirectional
  network tests.

Power-domain validation:

- On OK3572-C, 10 domains completed 1,030 runtime-PM cycles. The tests
  verified startup-protection release.
- Eight return-value injections on OK3572-C after successful operations
  checked idle-exit and firmware-readiness rollback, original errors
  and saved QoS. Retries succeeded after removing injection.
- 124 host model cases using the driver and genpd pass ASan and UBSan.
- Host fault injection covered normal power-on and late ON after a
  polling timeout across all 13 supported domains. Retries completed
  idle exit, shift-ready checks and QoS restore where applicable.
- Panthor jobs passed with and without domain-supply
  across runtime PM and suspend-to-idle cycles. Jobs also passed after
  an injected GPU power-off timeout at probe. The GPU regulator was
  always on.

Untested hardware and paths:

- NPU
- PCIe
- GPU rendering, DVFS and physical supply switching
- Video output and audio
- CPU rates above 1.2 GHz and voltage scaling
- Other low-speed external interfaces

Some files in this series are derived from the Forlinx OK3572-C BSP
Alpha1. Thanks to Forlinx for their support.
Thanks also to Rockchip's David Wu, Elaine Zhang, Finley Xiao, Frank
Wang, William Wu, and Ye Zhang for providing the driver source files.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
Changes in v7:
- Rebase onto the next branch of Ulf Hansson's linux-pm.git tree.
- Honor domain-supply on the GPU domain.
- Complete GPU power-on if shutdown at probe leaves the domain idle.
- Link to v6:
  https://patch.msgid.link/20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com

Changes in v6:
- Limit driver support to the 13 non-NPU domains.
- Fix retries after late power-on or a failed power-on rollback.
- Handle genpd initialization failures in a separate patch.
- Move PMU register handling changes into preparatory patches.
- Link to v5:
  https://patch.msgid.link/20261118-add-board-ok3572-c-pmdomain-v5-0-f1af919dd434@qq.com

Changes in v5:
- Rebase onto the next branch of Ulf Hansson's linux-pm.git tree.
- Link to v4:
  https://patch.msgid.link/20261104-add-board-ok3572-c-pmdomain-v4-0-15cf8b5a6e59@qq.com

Changes in v4:
- Drop generic pending-state tracking and power-off recovery; reuse the
  separate power-on rollback fix for firmware readiness errors.
- Support all 14 domains, including NPU voltage-domain control and
  cleanup after failed transitions.
- Retain boot-enabled IMG, VOP, VOP_PRE and VO domains until sync_state.
- Use firmware shift-ready naming for the GRF status.
- Build ungate write masks with unsigned arithmetic.
- Link to v3:
  https://patch.msgid.link/20261026-add-board-ok3572-c-pmdomain-v3-0-70d614d3d921@qq.com

Changes in v3:
- Track incomplete shutdowns to preserve QoS and complete firmware updates.
- Preserve pending memory resets across shutdown and cancel unfinished
  power-on requests.
- Attempt to restore the domain after power-off errors, while preserving
  the original error returned to genpd.
- Link to v2:
  https://patch.msgid.link/20261023-add-board-ok3572-c-pmdomain-v2-0-79ddd42e92c1@qq.com

Changes in v2:
- Split the original RK3572 support series by subsystem.
- Track low-level power-on and restoration separately. Retain unfinished
  memory resets across retries, avoid repeating completed resets, and
  preserve QoS snapshots when shutting down after a failed power-on.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com

---
Raw dmesg: see the v1 cover letter.

---
Cunhao Lu (6):
      pmdomain: rockchip: Use an unsigned clock-ungate mask
      pmdomain: rockchip: Allow per-domain idle and ACK status offsets
      pmdomain: rockchip: Allow a per-domain clock-ungate bank
      pmdomain: rockchip: Support active-low power-chain status
      pmdomain: rockchip: Handle pm_genpd_init() failures
      pmdomain: rockchip: Add RK3572 power domains

Finley Xiao (1):
      dt-bindings: power: rockchip: Add RK3572 power domains

 .../bindings/power/rockchip,power-controller.yaml  |  17 ++
 drivers/pmdomain/rockchip/pm-domains.c             | 244 +++++++++++++++++++--
 .../power/rockchip,rk3572-power-controller.h       |  30 +++
 3 files changed, 267 insertions(+), 24 deletions(-)
---
base-commit: df8979f53af17d5c2e3eaeda8c751cef78ef0f87
change-id: 20261023-add-board-ok3572-c-pmdomain-2f02da11386e

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

