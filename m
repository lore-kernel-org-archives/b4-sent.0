From: Joshua Horne <hornejd@etsu.edu>
Subject: [PATCH v6 0/5] drm/amd/pm: overdrive support for smu8
 (Carrizo/Stoney)
Date: Tue, 15 Dec 2026 22:50:08 -0500
Message-Id: <20261215-smu8-overdrive-v6-0-0182380f79f6@etsu.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WRy07DMBBFf6XyGiOP36kqxH8gFk48pqZNU+zEA
 lX9d5xUgtKK5ZXm3BmdOZGMKWIm69WJJCwxx+FQg35YkW7rDm9Io6+ZcMY1AAia+8nSoWDyKRa
 kkjPrhFHaK0MqdEwY4udS+PJ6yXlq37Eb55Z5YhvzOKSvZWOBee7f8gKUUaNFYKb1oXPNM455e
 kQ/kbm7iF+aM3VHi0pLbRvmHIBGc0PLKxrYHS0rzWUwEMB5EO6GVtf0/W5VadQmCNM0jHN2RZ8
 vWhJ+TFX3eHFFeszZLbrXq83fo3K339H9MOymI61yaeEUqETLvGJd9aZ/yp9mwa3LSLuh7+NYH
 ynBglfBylaBE8Gy1mhtHFYxtgGPYJ3Ctqlnnb8BwyovcA0CAAA=
X-Change-ID: 20261113-smu8-overdrive-4208a3756d57
To: Alex Deucher <alexander.deucher@amd.com>, 
 Kenneth Feng <kenneth.feng@amd.com>
Cc: =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Timur_Krist=C3=B3f?= <timur.kristof@gmail.com>, 
 Lijo Lazar <lijo.lazar@amd.com>, Melissa Wen <mwen@igalia.com>, 
 amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797393164; l=7087;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=pqxAfac+B/4HcfYUHWlhggzCIlROdfyBGTImUU6B1R0=;
 b=q2zmiHWiToXmbs1GnTOIGfBjETaNz6XY+yVnf4ByGyOo4VW+mWPLp5GvfTYRML01xH93HdDSD
 njGWr+MX7m8BEeeTLXGChvyegjHOxLAtjYWPIvIb+GbvcBVydZfywk9
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series implements pp_od_clk_voltage for the smu8 backend, so the
graphics DPM levels of Carrizo and Stoney can be underclocked and
undervolted, or overclocked where the VBIOS declares an overdrive
limit. It uses the existing smu7 format, so no new interface is added,
and stays behind PP_OVERDRIVE_MASK.

smu8 uploads two voltages per graphics DPM level: GfxVid from
vdd_gfx_dependency_on_sclk and GnbVid from vddc_dependency_on_sclk.
The series only edits GfxVid. On the A10-8700P, editing it moves the
VDDGFX voltage the SMU reports (SMUSVI_GFX_CURRENTVID); the BKDGs
(50742, 55072, table 9) put VDDGFX on its own SVI2 port, separate from
VDD and VDDNB. GnbVid keeps its VBIOS value. The allowed range is the
GfxVid range of the enabled VBIOS levels, so nothing goes above the
highest stock graphics voltage.

Of the other APU backends with overdrive, cyan_skillfish also edits the
voltage (OD_VDDC); smu10 (Raven/Picasso), renoir, vangogh, yellow_carp,
smu_v13_0_4, smu_v13_0_5, smu_v14_0_0 and smu_v15_0_0 allow clock edits
only. I can send a clock-only version if that is preferred.

The series applies on top of "drm/amd/pm: keep smu8 sclk level lookups
within the table" [1], which is a fix on its own. Patch 1 fixes the
existing clock table upload and does not depend on the rest. Patch 2
keeps the level lookups within the levels the SMU enables, which
matters once overdrive can lower those levels.

Known limitation: DCE 11.0 reads the sclk levels only once, so after a
large underclock its bandwidth calculations still assume the VBIOS
clocks. smu7 and vega10 overdrive have the same issue on DCE 11.2/11.22
(Polaris, VegaM) and DCE 12.0 (Vega10); the fix belongs in DC.

If the clock table upload after a commit fails, the driver keeps the
table the SMU has and the commit stays pending until a later power
state readjustment uploads it. "c" still reports success then, as with
smu7 and vega10 overdrive: power_state_management() ignores the result
of phm_set_power_state().

Tested on an A10-8700P (ASUS X555DA) with the stock firmware and v2 of
[1], on a kernel with KASAN, UBSAN and lockdep: underclocking,
undervolting, invalid input, a commit racing another writer's edits, a
failed upload (injected), and S3; the SMU enables six of the eight VBIOS
sclk levels, and traced SMU messages never named a level it had not
enabled. This VBIOS sets no overdrive limit; with firmware patched to
set one and to enable all eight levels, the top level ran at 847 MHz
instead of 800 under a short GPU load. Stoney is untested; Tested-by
from Stoney owners would be welcome, or the series can be limited to
CHIP_CARRIZO.

Changes in v6 (after the Sashiko review of v5):
- 4/5: if the clock table upload fails, restore the dependency tables,
  leave the power states as they are, and still finish the power state
  readjustment (Sashiko)
- 4/5: cache U32_MAX instead of 0, so that SclkHardMin is always sent
  again after an upload; no visible effect with current callers
  (Sashiko)
- 3/5, 4/5: drop comments that repeat the code
- Cover: describe a failed upload and name the tested firmware

Changes in v5 (after the Sashiko review of v4):
- New 1/5: check the PLL divider lookups of the clock table upload
  (Sashiko)
- New 2/5: search only the sclk levels the SMU enables, so a lookup
  never selects a level the SMU does not enable (Sashiko)
- 3/5: keep overdrive disabled if the SMU's sclk level count is invalid
  (Sashiko)
- 4/5: refuse an edit whose PLL lookup fails instead of keeping the
  unrounded clock (Sashiko)
- 4/5: check only the enabled levels on commit, so that the VBIOS clocks
  of the other levels no longer block a commit, and refuse a changed
  clock equal to one of them (Sashiko)
- 4/5: never send a SoftMin level above the SoftMax level for the
  bootup clock (Sashiko)
- 4/5: keep a commit pending if the clock table upload fails
- 5/5: say in the kernel-doc that there is no mclk range or "m" command
- Based on [1]; the cover lists it as a prerequisite so that tools
  apply it first

Changes in v4 (after the reviews of v3 by Timur Kristóf and Sashiko):
- Dropped v3 1/4, which moved smu8_populate_umdpstate_clocks(); 2/3
  declares it instead (Timur)
- 1/3: read the levels once, after the first clock table upload, so a
  resume keeps the user's settings (Sashiko)
- 2/3: upload the levels as checked by the commit, not later edits
  (Sashiko)
- 2/3: name the dependency on [1]; explain why two levels cannot share
  a clock (Sashiko)
- 2/3: drop the claims that a level switches to its new clock the next
  time the GPU enters it and that no other backend forces a level
  change (Timur)
- 3/3: drop the same claim from the kernel-doc (Timur)
- 3/3: say in the kernel-doc that a clock is rounded down
- Cover: what GfxVid and GnbVid drive, which other APUs have overdrive
  (Timur), and which DCE versions share the known limitation
- 1/3, 2/3, 3/3: corrected and trimmed comments and commit messages

Changes in v3:
- Sent the lookup fix (v2 1/5) on its own [1]
- 3/4: removed two redundant comments
- Rebased onto amd-staging-drm-next

Changes in v2 (only 4/5 was resent [2], after the Sashiko review):
- 4/5: resend SclkHardMin after a commit
- 4/5: keep the exact clock for a level's VBIOS clock and the OD_RANGE
  limits

I used an AI coding assistant (Claude Code) for this series. It wrote
the code, the changelogs and a draft of this letter, and wrote and ran
the test scripts on my hardware. I reviewed the series and the test
results, and I am responsible for it.

[1] https://lore.kernel.org/amd-gfx/20261210-smu8-sclk-lookup-fix-v2-1-4e80d50c1116@etsu.edu/
[2] https://lore.kernel.org/amd-gfx/179481705669.12281.9149615824591242380@etsu.edu/
v5: https://lore.kernel.org/amd-gfx/20261215-smu8-overdrive-v5-0-e67f37990220@etsu.edu/
v4: https://lore.kernel.org/amd-gfx/20261210-smu8-overdrive-v4-0-24f71f1ad13a@etsu.edu/
v3: https://lore.kernel.org/amd-gfx/20261205-smu8-overdrive-v3-0-46890aa116e7@etsu.edu/
v1: https://lore.kernel.org/amd-gfx/20261113-smu8-overdrive-v1-0-763f07bdfca9@etsu.edu/

---
Joshua Horne (5):
      drm/amd/pm: check the smu8 clock divider lookups
      drm/amd/pm: keep smu8 sclk level lookups within the enabled levels
      drm/amd/pm: show the smu8 overdrive sclk table
      drm/amd/pm: allow editing the smu8 overdrive sclk table
      drm/amd/pm: stop disabling overdrive on Carrizo and Stoney

 drivers/gpu/drm/amd/pm/amdgpu_pm.c                 |   7 +
 drivers/gpu/drm/amd/pm/powerplay/hwmgr/hwmgr.c     |   1 -
 .../gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c    | 418 +++++++++++++++++++--
 .../gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.h    |   9 +
 4 files changed, 403 insertions(+), 32 deletions(-)
---
base-commit: 64181d5f84b51a3f80b7667ae468891de18a5eb9
change-id: 20261113-smu8-overdrive-4208a3756d57
prerequisite-message-id: <20261210-smu8-sclk-lookup-fix-v2-1-4e80d50c1116@etsu.edu>
prerequisite-patch-id: 6f06b1cdf712885fd75b99d6ffaf17a42d9d7455

