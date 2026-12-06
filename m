From: Joshua Horne <hornejd@etsu.edu>
Subject: [PATCH v3 0/4] drm/amd/pm: overdrive support for smu8
 (Carrizo/Stoney)
Date: Sat, 05 Dec 2026 23:52:03 -0500
Message-Id: <20261205-smu8-overdrive-v3-0-46890aa116e7@etsu.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0JmbU1LhaIr72FYQDvImAimQxsN6
 d0tuHb5kvffX4HREzJcihU8RmKapwz6UIAdu+mOglxmKGVZK6W04GdoxBzRO08RxamUTadNVbv
 KQB69PA703oO39scc+gfaZatsxki8zP6zP0a1eX/jUQkpTK0HaXo32O58xYXDEV2ANqX0BbjCS
 L29AAAA
X-Change-ID: 20261113-smu8-overdrive-4208a3756d57
To: Alex Deucher <alexander.deucher@amd.com>, 
 Kenneth Feng <kenneth.feng@amd.com>
Cc: =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Timur_Krist=C3=B3f?= <timur.kristof@gmail.com>, 
 Lijo Lazar <lijo.lazar@amd.com>, amd-gfx@lists.freedesktop.org, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796532739; l=3200;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=O/bmGRNUN+DPT9LaK44xHhbimGR0L5BDsADd4pko3mg=;
 b=C1ynudDN6Ie+ajBMWibkXGJefjHpLsCITTVxL9uYp6a6SwyCduSqW/Alt2zEH4xmWeFk3AGZA
 rii2pvFieOAAh+BZzXXbT9VqlmImVNfDIQZxY5w+XuYzjlhPuLrvN1V
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series implements pp_od_clk_voltage for the smu8 backend, so the
graphics DPM levels of Carrizo and Stoney can be underclocked and
undervolted, or overclocked where the VBIOS declares an overdrive
limit. It uses the smu7 format and stays behind PP_OVERDRIVE_MASK.

The voltage is GfxVid, which drives the separate VDDGFX rail; the NB
rail is not touched. The allowed range is the GfxVid range of the
enabled VBIOS levels, so nothing goes above the highest stock graphics
voltage. Earlier APU overdrive support is clock-only; I can send a
clock-only version if that is preferred. Patch 4 documents in the
kernel-doc that a committed level takes effect the next time the GPU
enters it.

The series is meant to go in after "drm/amd/pm: keep smu8 sclk level
lookups within the table" [1], which was patch 1 of v1 and v2 and is
now sent on its own. The series applies and builds without it, but with
the highest level underclocked below the display's minimum engine
clock, the SclkHardMin lookup returns an index past the end of the
table, and that fix selects the highest level instead.

Known limitation: DCE 11 reads the sclk levels only once, so after a
large underclock its bandwidth calculations still assume the VBIOS
clocks. smu7 and vega10 overdrive have the same issue on DCE 11.2 and
DCE 12; the fix belongs in DC.

Tested on an A10-8700P (ASUS X555DA): underclocking, undervolting,
invalid input and S3. This VBIOS has no overdrive limit, so
overclocking is untested. Stoney is untested as well; Tested-by from
Stoney owners would be welcome, or the series can be limited to
CHIP_CARRIZO.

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
the build checks and test scripts. I reviewed the series, ran the tests
on my hardware, and I am responsible for it.

[1] https://lore.kernel.org/amd-gfx/20261205-smu8-sclk-lookup-fix-v1-1-e16f35ce434c@etsu.edu/
[2] https://lore.kernel.org/amd-gfx/179481705669.12281.9149615824591242380@etsu.edu/
v1: https://lore.kernel.org/amd-gfx/20261113-smu8-overdrive-v1-0-763f07bdfca9@etsu.edu/

---
Joshua Horne (4):
      drm/amd/pm: move smu8_populate_umdpstate_clocks() up
      drm/amd/pm: show the smu8 overdrive sclk table
      drm/amd/pm: allow editing the smu8 overdrive sclk table
      drm/amd/pm: stop disabling overdrive on Carrizo and Stoney

 drivers/gpu/drm/amd/pm/amdgpu_pm.c                 |   6 +
 drivers/gpu/drm/amd/pm/powerplay/hwmgr/hwmgr.c     |   1 -
 .../gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.c    | 325 ++++++++++++++++++++-
 .../gpu/drm/amd/pm/powerplay/hwmgr/smu8_hwmgr.h    |   8 +
 4 files changed, 326 insertions(+), 14 deletions(-)
---
base-commit: 910fd45c4364d29810d0d10e848f8f7ef4e7b3ef
change-id: 20261113-smu8-overdrive-4208a3756d57

