From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Subject: [PATCH v16 00/70] Qualcomm CPR3/CPR4/CPRh support for MSM8996,
 MSM8998 and SDM630/660
Date: Sat, 19 Dec 2026 01:11:26 +0200
Message-Id: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJ69JWsC/y2N2w6CMBBEf4Xss03a0gL6K4aH7rLFmnCxBUNC+
 Her+HgmZ2Z2SBwDJ7gVO0R+hxSmMYOqLgXQw409i9DlALTUlWy0ETTHUvR+E4xMaG3n0VjI+hz
 Zh+23dW9PTis+mZZv/29Efq35ZDk1QJdY0DQMYbkVhqlCaiQRK1saz1K7TkkvS+VMfbUaa+e9q
 6E9jg+WtDTTuQAAAA==
X-Change-ID: 20260824-cpr3-gfx-ebecb55dfb45
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@somainline.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Konrad Dybcio <konradybcio@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=14574;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=E5lrQ9vnFjY/skziJM3ZdxDMrWbNqBw8/B5FLmnrr9E=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2j9r/N0It//1uWWYCzJeDu6D7woSeTwjtVM
 qHvKq3utJaJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9owAKCRCLPIo+Aiko
 1QTwB/4nQhzg0EfpBozXMphJoE24Fx7JQz6t7v2tFz8WAZFVqlxHwYp2jIFmwpiJI5OgI/KxyOR
 wkD1nKr5utjAAL+XLZVleif4balee0pnxaZiSvFOB8KLxGzYegjIburS/6PVl211+WFbHilXKw0
 VYh1Tb2on6plrSfiKeayhFUMx7IwEYWb/hHj0S9BzK/3I4yn0Gz9tHnK3Mr7ZcRs5XJj8hZeyLN
 vdcGN4Bhx51dTzGxC4M/lIWEePouMvhLbV2Sx9ZvaLKAgBp/0QSU/rNVdR+SMSZLsx8YGKhC7af
 fiSQjHn/lDWHSro9DmjKuIrxIkzxLR1W3Yx+Y+MEMDXofvZY
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPU and GPU rails of MSM8996, MSM8998 and SDM630/660 are factory
characterised, but upstream ignores those fuses. The rails run at
board-fixed voltages chosen to be safe for the worst part, or, on
MSM8998 and SDM630/660, the CPUs never leave the frequency the
bootloader left, because nothing programs the OSM and the CPRh it
depends on. Boards cope on their own: db820c pins VDD_APCC at 980 mV,
Sony Tone pins VDD_GFX at 1015 mV "to avoid random crashes", and the
SDM660 GPU OPPs above 266 MHz are commented out to keep it from hanging
under load.

This is a continuation of the CPR3/CPR4/CPRh series last posted by
Konrad as v15 [1]. The review there asked for less in one driver, so
instead of a single CPR3+ driver covering every generation, there is a
driver per controller, all built on cpr-common:

- cprh: the CPR-Hardened controller of MSM8998 and SDM630/660, which
  runs its closed loop in hardware for the OSM. The OSM programming is
  split out of qcom-cpufreq-hw into qcom-cpufreq-osm, which builds the
  lookup table from the OPPs and the CPRh corners instead of DT tables.
- cpr3-gfx: the GPU rail of MSM8996, MSM8996Pro and MSM8998, open loop
  first, then the software closed loop, aging compensation and the fused
  closed-loop offsets.
- cpr4-gfx: on SDM630/660 the GPU runs from CX through a head switch,
  so the GFX CPR only switches the memory accelerator around the CX
  levels.
- cpr3-cpu: the shared CPU and CBF rail of MSM8996 and MSM8996Pro, with
  the cluster LDOs and aging compensation.

The corner voltages, quotients and adjustments follow the vendor
drivers and their per-SoC tables. Per-OPP DT properties can only
describe one speed bin, so those tables live in the drivers and the DT
only carries the corners and the fuses.

The A5xx GPU gets the GX, rail and MX power domains, with the corner
and MX votes in its OPP table, and the MSM8996 CPUs and CBF vote their
CPR corners. The drivers keep working with existing device trees: the
GPU keeps its single power domain and fixed rail, and the MSM8996 CPUs
keep cpufreq without a CPR domain. The GFX CPR requires a vdd supply,
so the DT patch adding it wires the rail on every board at once.

A few core fixes came out of this work: a regulator that fails to
register leaves its supply notifier behind, stepped voltage changes
fail their last step, and genpd cannot drop a vote translated through
required-opps. The SAW and SPM fixes found along the way are sent
separately.

Tested on db820c (APQ8096 v3.1), Open-Q 835 HDK (APQ8098) and IFC6560
(SDA660): CPU frequency scaling across the CPR corners, GPU rendering
with kmscube and glmark2, and boots at every intermediate DT state of
the series as well as with the unmodified device trees. MSM8996Pro CPU
scaling has only run on the APQ8096SG db820c of the drm/ci farm, and
the MSM8996Pro GFX closed loop has not been tested on hardware.

The patches are grouped by the tree that takes them, fixes first and
bindings before the code: drm/msm (1-4), regulator (5-9), mfd (10), qcom
soc (11), clk (12-13), pmdomain (14-46), cpufreq (47-52) and qcom DT
(53-70).

The drm/msm, regulator, mfd, qcom soc and clk groups have no
dependencies and can be applied on their own. Three groups need patches
from another tree:
- pmdomain: the CPR drivers call qcom_smem_get_soc_version(), added by
  patch 11. It could go through the pmdomain tree with an ack, or come
  from an immutable branch.
- cpufreq: the OSM driver (49-50) includes <soc/qcom/cpr.h>, added by
  the CPRh driver (32), so it needs the pmdomain group first, through an
  ack or a later release. Patches 47, 48, 51 and 52 do not depend on it.
- qcom DT: the MSM8996 boards use the regulator mode constants added by
  patch 7, and the GPU, CPU and CBF nodes need the CPR drivers at
  runtime: without them the GPU, and with it the display, never probes
  and the MSM8996 cpufreq never binds. The DT should land with the
  drivers or after them.
The drivers themselves work with the existing device trees, so the
driver groups can land in any order.

[1] https://lore.kernel.org/lkml/20240708-topic-cpr3h-v15-0-5bc8b8936489@linaro.org/

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
Changes in v16:
- Split the CPR3+ driver: CPRh only in cprh.c, new cpr3-gfx, cpr4-gfx
  and cpr3-cpu drivers, with the software closed loop, the corner
  arithmetic and the aging measurement shared in cpr-common.
- Moved the MSM8998/SDM630/660 OSM programming to qcom-cpufreq-osm,
  programmed once at probe, LUT derived from the OPPs and CPRh corners,
  filtered by speed bin.
- Added SDM630 and SDM660 CPRh and OSM support.
- Added the GFX CPR for MSM8996, MSM8996Pro, MSM8998 and SDM630/660 and
  the MSM8996/MSM8996Pro CPU CPR3 with the cluster LDO driver.
- Followed the vendor corner calculations and tables; dropped
  qcom,opp-fuse-level and the DT OSM parameters, and with it the
  opp-v2-qcom-level binding changes.
- One binding patch per device, covering all SoCs.
- Added the A5xx GPU power domains and speed bin maps, the MSM8996 CPU
  and CBF CPR votes and the DT for all boards.
- Added the regulator and genpd fixes.
- Added the A5xx resume power-down fix, the cpufreq-dt blocklist for
  SDM630/660, the MSM8998 CPU cooling maps and the MSM8996Pro GPU speed
  bin fuse; grouped the patches by tree.
- CPRh: per-corner voltage limits and per-speed-bin fmax and reference
  voltages, as in the vendor tables.
- Bindings: SoC compatibles only, SDM660 GFX falls back to SDM630;
  dropped the bare qcom,cpr3 and qcom,cpr4 and the qcom,cprh fallback.
- The CPR drivers are not removable; OSM gets the CPRh data from
  cprh_init_corners() instead of the genpd device drvdata.
- Link to v15: https://lore.kernel.org/lkml/20240708-topic-cpr3h-v15-0-5bc8b8936489@linaro.org/

---
AngeloGioacchino Del Regno (9):
      dt-bindings: soc: qcom: cpr3: add the CPRh controllers
      pmdomain: qcom: cpr: Move common functions to new file
      pmdomain: qcom: cpr-common: Add support for flat fuse adjustment
      pmdomain: qcom: cpr-common: Add threads support
      pmdomain: qcom: Add a driver for CPR-Hardened
      cpufreq: qcom-hw: Add kerneldoc to some functions
      cpufreq: qcom: Add CPRh aware OSM driver for MSM8998
      arm64: dts: qcom: msm8998: Configure CPRh
      arm64: dts: qcom: msm8998: Configure SAWs and cpufreq_hw

Dmitry Baryshkov (58):
      drm/msm/a5xx: power the GPU down again when its resume fails
      dt-bindings: display: msm: gpu: describe the A5xx GX and rail power domains
      drm/msm/a5xx: support the GX and rail power domains
      drm/msm/a5xx: map the A508, A509 and A512 speed bin fuses
      regulator: core: drop the supply event forwarding when registration fails
      regulator: core: don't fail the last step of a stepped voltage change
      regulator: dt-bindings: qcom,spmi: document the regulator modes
      regulator: dt-bindings: add the MSM8996 Kryo CPU cluster LDO
      regulator: add a driver for the MSM8996 Kryo CPU cluster LDO
      dt-bindings: mfd: syscon: add the MSM8996 APCC global block
      soc: qcom: smem: add a helper to read the SoC version
      dt-bindings: clock: qcom,msm8996-cbf: describe the CPR power domain
      clk: qcom: clk-cbf-8996: vote the CPU rail level of the fabric rate
      pmdomain: core: don't translate a dropped vote to the parent
      dt-bindings: soc: qcom: cpr3: add the GFX CPR controllers
      dt-bindings: soc: qcom: cpr3: add the MSM8996 CPU CPR3 controller
      pmdomain: qcom: cpr: Constify the ACC register sequences
      pmdomain: qcom: cpr-common: Make the quotient fuse optional
      pmdomain: qcom: cpr-common: look the frequency up in the consumer's speed bin
      pmdomain: qcom: cpr-common: read quotient offsets split across two cells
      pmdomain: qcom: cpr-common: keep the fused voltage before rounding
      pmdomain: qcom: add the CPR3 register map
      pmdomain: qcom: cpr-common: add the corner arithmetic helpers
      pmdomain: qcom: cpr-common: add the CPR3 software closed loop
      pmdomain: qcom: cpr-common: add the corner threshold restriction
      pmdomain: qcom: cpr-common: add the CPR3 aging measurement
      pmdomain: qcom: cprh: add SDM660 support
      pmdomain: qcom: cpr3-gfx: Add MSM8996 GFX CPR3 driver
      pmdomain: qcom: cpr3-gfx: Implement closed-loop voltage control
      pmdomain: qcom: cpr3-gfx: compensate for silicon aging
      pmdomain: qcom: cpr3-gfx: apply the MSM8996 fused closed-loop offsets
      pmdomain: qcom: cpr3-gfx: run the closed loop on MSM8996Pro
      pmdomain: qcom: cpr3-gfx: add MSM8998 support
      pmdomain: qcom: cpr3-gfx: interpolate the MSM8996 open-loop voltages
      pmdomain: qcom: add the SDM630 GFX CPR4 driver
      pmdomain: qcom: add the MSM8996 CPU CPR3 driver
      pmdomain: qcom: cpr3-cpu: run the CPU clusters from their LDOs
      pmdomain: qcom: cpr3-cpu: add MSM8996Pro support
      pmdomain: qcom: cpr3-cpu: compensate for silicon aging
      cpufreq: qcom-osm: add SDM630 and SDM660 support
      cpufreq: blocklist SDM630 and SDM660 in cpufreq-dt-platdev
      cpufreq: qcom-nvmem: attach the MSM8996 CPUs to their CPR domain
      dt-bindings: arm: qcom: move the OnePlus 3T to the MSM8996 Pro list
      arm64: dts: qcom: msm8996-oneplus3t: use the MSM8996 Pro SoC description
      arm64: dts: qcom: msm8996pro: read the GPU speed bin from its own fuse
      arm64: dts: qcom: sdm660: don't merge the SDM630 GPU OPPs into the SDM660 table
      arm64: dts: qcom: sdm660: use the SDM660 GPU bandwidth
      arm64: dts: qcom: apq8096sg-db820c: raise the GPU rail limit
      arm64: dts: qcom: msm8996: Add and wire the GFX CPR3 node
      arm64: dts: qcom: msm8996: scale the CPU rail through the CPR3
      arm64: dts: qcom: msm8996: add CPU cooling maps
      arm64: dts: qcom: msm8996pro: scale the CPU rail through the CPR3
      arm64: dts: qcom: msm8998: add CPU cooling maps
      arm64: dts: qcom: msm8998: wire up the GFX CPR
      arm64: dts: qcom: sdm630: add the L2 SAWs
      arm64: dts: qcom: sdm630/660: enable CPU frequency scaling
      arm64: dts: qcom: sdm630: add CPU cooling maps
      arm64: dts: qcom: sdm630: scale the GPU rail through the GFX CPR

Konrad Dybcio (3):
      pmdomain: qcom: cpr: Use u64 for frequency
      MAINTAINERS: Include new Qualcomm CPR drivers in the file list
      dt-bindings: cpufreq: Add MSM8998 and SDM630/SDM660 CPUFREQ HW

 Documentation/devicetree/bindings/arm/qcom.yaml    |    2 +-
 .../bindings/clock/qcom,msm8996-cbf.yaml           |   13 +
 .../bindings/cpufreq/qcom,msm8998-cpufreq-hw.yaml  |  149 ++
 .../devicetree/bindings/display/msm/gpu.yaml       |   41 +-
 Documentation/devicetree/bindings/mfd/syscon.yaml  |    1 +
 .../bindings/regulator/qcom,msm8996-kryo-ldo.yaml  |   50 +
 .../bindings/regulator/qcom,spmi-regulator.yaml    |   13 +
 .../devicetree/bindings/soc/qcom/qcom,cpr3.yaml    |  694 ++++++
 MAINTAINERS                                        |   10 +-
 arch/arm64/boot/dts/qcom/apq8096-db820c.dtsi       |   32 +-
 arch/arm64/boot/dts/qcom/apq8096-ifc6640.dts       |   49 +
 arch/arm64/boot/dts/qcom/apq8096sg-db820c.dts      |    4 +
 arch/arm64/boot/dts/qcom/msm8996-mtp.dts           |   44 +
 .../boot/dts/qcom/msm8996-oneplus-common.dtsi      |   28 +-
 arch/arm64/boot/dts/qcom/msm8996-oneplus3.dts      |    1 +
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts     |    3 +-
 .../boot/dts/qcom/msm8996-sony-xperia-tone.dtsi    |   26 +-
 .../arm64/boot/dts/qcom/msm8996-xiaomi-common.dtsi |   21 +
 arch/arm64/boot/dts/qcom/msm8996.dtsi              |  939 +++++++-
 .../boot/dts/qcom/msm8996pro-xiaomi-natrium.dts    |    4 +
 arch/arm64/boot/dts/qcom/msm8996pro.dtsi           |  431 ++++
 arch/arm64/boot/dts/qcom/msm8998-clamshell.dtsi    |    4 +
 arch/arm64/boot/dts/qcom/msm8998-fxtec-pro1.dts    |    4 +
 arch/arm64/boot/dts/qcom/msm8998-mtp.dts           |    4 +
 .../boot/dts/qcom/msm8998-oneplus-common.dtsi      |    5 +
 .../boot/dts/qcom/msm8998-sony-xperia-yoshino.dtsi |    4 +
 arch/arm64/boot/dts/qcom/msm8998-xiaomi-sagit.dts  |    4 +
 arch/arm64/boot/dts/qcom/msm8998.dtsi              | 1052 +++++++-
 arch/arm64/boot/dts/qcom/sdm630.dtsi               |  795 +++++-
 arch/arm64/boot/dts/qcom/sdm660.dtsi               |  358 ++-
 drivers/clk/qcom/clk-cbf-8996.c                    |  127 +
 drivers/cpufreq/Kconfig.arm                        |   16 +
 drivers/cpufreq/Makefile                           |    1 +
 drivers/cpufreq/cpufreq-dt-platdev.c               |    4 +
 drivers/cpufreq/qcom-cpufreq-hw.c                  |   55 +
 drivers/cpufreq/qcom-cpufreq-nvmem.c               |   20 +-
 drivers/cpufreq/qcom-cpufreq-osm.c                 | 1509 ++++++++++++
 drivers/gpu/drm/msm/adreno/a5xx_catalog.c          |   24 +
 drivers/gpu/drm/msm/adreno/a5xx_gpu.c              |  107 +-
 drivers/gpu/drm/msm/adreno/a5xx_gpu.h              |    2 +
 drivers/pmdomain/core.c                            |    9 +
 drivers/pmdomain/qcom/Kconfig                      |   76 +
 drivers/pmdomain/qcom/Makefile                     |    5 +
 drivers/pmdomain/qcom/cpr-common.c                 |  823 +++++++
 drivers/pmdomain/qcom/cpr-common.h                 |  254 ++
 drivers/pmdomain/qcom/cpr.c                        |  409 +---
 drivers/pmdomain/qcom/cpr3-cpu.c                   | 2531 ++++++++++++++++++++
 drivers/pmdomain/qcom/cpr3-gfx.c                   | 1903 +++++++++++++++
 drivers/pmdomain/qcom/cpr3-regs.h                  |  100 +
 drivers/pmdomain/qcom/cpr4-gfx.c                   |  136 ++
 drivers/pmdomain/qcom/cprh.c                       | 2364 ++++++++++++++++++
 drivers/regulator/Kconfig                          |   13 +
 drivers/regulator/Makefile                         |    1 +
 drivers/regulator/core.c                           |   14 +-
 drivers/regulator/qcom-kryo-ldo.c                  |  213 ++
 drivers/soc/qcom/smem.c                            |   23 +
 .../dt-bindings/regulator/qcom,spmi-regulator.h    |   13 +
 include/linux/soc/qcom/smem.h                      |    1 +
 include/soc/qcom/cpr.h                             |   33 +
 59 files changed, 15096 insertions(+), 475 deletions(-)
---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20260824-cpr3-gfx-ebecb55dfb45

Best regards,
--  
With best wishes
Dmitry

