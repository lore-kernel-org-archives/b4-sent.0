From: Dmitry Bakhmatov <desmitry@gmail.com>
Subject: [PATCH v7 0/3] drm/amd/display: Flips that wait for the longest
 frame with VRR
Date: Wed, 30 Dec 2026 11:23:05 +0500
Message-Id: <20261230-amdgpu-vrr-flips-v7-0-6fc6881b138c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XPy07DMBAF0F+pvMbIHid+dMV/IBZ+jFOjponsN
 gJV+XfssoEIkeWV7pzRvZOCOWEhx8OdZFxSSdOlBvV0IP5kLwPSFGomwEByAEntGIb5RpecaTy
 nuVDUGri0LlofSD2bM8b08SBf375zubl39NfmtMYpleuUPx8/F956//ALp4wq1IxH45jm7GUYb
 To/+2kkjV/gJ6D+AKACRokIaL0Wot8CYg8QFdCdQ6+NET7oLdDtAV0FrDaWK1tHRNgC/R7Qtwm
 9BKN6x6LDLSD3AFmBoFUEwznz6teEdV2/ALVgTcgHAgAA
X-Change-ID: 20261226-amdgpu-vrr-flips-e88216abfacd
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Matthew Schwartz <matthew.schwartz@linux.dev>, 
 "Mario Limonciello (AMD)" <superm1@kernel.org>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 stable@vger.kernel.org, Dmitry Bakhmatov <desmitry@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798611785; l=8330;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=QuWPUsU0/5SIVVhI0UgCHaQOk/AhLFa/h6oI0tx/7FQ=;
 b=i08czA/PhF+w6pSHD0F1Z9QEOnCuUjphct3zO/MC91nWvL2U9g5atlEvxuhdha/mqlDyCwlzS
 8pCK+OQcUsgBDxdsHkq4GyL+ydzSfHLaH0+05xXBGF4tmHwzGhHIf8D
X-Developer-Key: i=desmitry@gmail.com; a=ed25519;
 pk=lJv59z4AIW1AfI0D9dlxK1pliw24aDiWFTmi63+OrQI=
X-Endpoint-Received: by B4 Relay for desmitry@gmail.com/20261226 with auth_id=2000
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With adaptive sync, two things make a new frame wait on DCN for up to the
longest refresh of the display, 33 ms on a 30-120 Hz panel:

- since 7.2, a flip that is queued right after the one before it;
- a flip that comes while BTR repeats a frame, for instance the first one
  after a key press on an idle desktop.

The first showed up as a stutter: a compositor that scans out the buffers
of a fullscreen client directly commits right after the flip event.

The first patch is about frames with more than 8191 lines, the second needs
it for the first point and the third is about the second one.

Tested with 7.4.0 on a Lenovo XiaoXin Pro 14 (83LR, Radeon 880M, DCN 3.5,
eDP 2880x1800, 30-120 Hz), some of it also with the sync near the end of
the blanking, as in CVT-RB2. A small program is the DRM master, flips
between black buffers at given moments and compares the timestamps of the
flip events. It can be shared.

Flips with adaptive sync that were shown only after the longest frame:

  0 to 4 ms after the event of the flip before             0 of 3640
  after a pause, around the switch of VRR, and on the
  event of a vblank                                        0 of 4500
  0 to 1 ms after an immediate flip in the front porch     0 of 3600
  0 to 12 ms after an immediate flip during the picture   10 of 1400
  0 to 4 ms after a move of an overlay cursor             12 of 1500

Without the patches, 107 of 280 flips got stuck that came 0 and 50 us after
the event of the flip before. The last two rows are what the second patch
leaves open. That could be closed without any waiting: if a flip is still
pending at VUPDATE, the interrupt handler could let the next frame end
early, by v_total_max = v_total_min or by another manual trigger as soon as
the picture has begun. I have not tried it, and can do so if you prefer
that to the wait.

KUnit tests of amdgpu_dm: the new one passes, the others pass and fail with
and without the patches alike. Built as modules, they link.

Not tested: other generations of DCN, DCE, external displays, and the first
patch on a display that needs it.

Investigated and written with the help of Claude Code (Claude Opus 5.6).

---
Changes in v7:
- 2/3: Record when the VUPDATE interrupt is switched on, instead of asking
  whether the commit switches VRR on or is a modeset. That missed the first
  flip after a CRTC was enabled with VRR on, and after a GPU reset. Found
  by sashiko.
- Only the first vblank after the interrupt was switched on is affected.
  Compiled and run through KUnit, not measured again: the numbers are those
  of v6.
- Link to v6: https://patch.msgid.link/20261227-amdgpu-vrr-flips-v6-0-d87f29110c78@gmail.com

Changes in v6, all but the last two found by sashiko:
- Order: the patch for the scanout position comes first now, as the
  throttling relies on it.
- 2/3: Record times instead of vblank counts, and compare them with the
  start of the vblank. They can't become valid again after a modeset, a
  reset or an overflow, so there is nothing to forget and no flag for it.
  It also takes one read of the position instead of a loop with the counter.
- 2/3: Leave the hardware alone during a GPU reset.
- 2/3: Skip the old wait on DCN with VRR, which never waited.
- 2/3: Record a flip after it is programmed.
- 3/3: No change in the code. Measured again: 6 of 700 first flips after a
  pause took more than 9.5 ms.
- The two flips of v5 that I couldn't explain weren't stuck: the test
  program itself had queued them 20 and 25 ms after the flip before. One of
  them was without adaptive sync, and so was half of the 10920, so that row
  only counts flips with it now.
- Link to v5: https://patch.msgid.link/20261227-amdgpu-vrr-flips-v5-0-9562975b0fbe@gmail.com

Changes in v5, all found by sashiko:
- 1/3: Read the vblank counter and the position in one loop. That takes
  about a third of the register reads, also for immediate flips.
- 1/3: Forget the recorded VUPDATE when VRR is switched on and at a
  modeset, so that the first flip after a modeset isn't checked against an
  old one.
- 1/3: Don't wait in a front porch that is stretched already, which could
  take the whole timeout when VRR was switched on.
- 1/3: Take the front porch from the timing of the stream.
- 2/3: No change in the code. Measured again: 8 of 700 first flips after a
  pause took more than 9.5 ms.
- 3/3: Add the Fixes tag.
- Link to v4: https://patch.msgid.link/20261227-amdgpu-vrr-flips-v4-0-a89a17af9bf2@gmail.com

Changes in v4:
- 1/3: Wait in one place, right before programming, with dc_lock held and
  not longer than the shortest frame takes. The interrupt handler only
  records the VUPDATE, without a lock and only while VRR is active.
- 1/3: Record the vblank whose front porch a flip ends when the flip is
  programmed, not when its event is sent. This covers what sashiko-bot
  found in v3: full updates, a commit that is preempted, and updates of an
  overlay cursor, which have no event.
- 1/3: Do that for flips during the picture as well. v3 missed them: an
  ordinary flip in the vblank after one got stuck.
- 2/3: No change in the code, measured again.
- 3/3: New, also found by sashiko.
- Link to v3: https://patch.msgid.link/20261227-amdgpu-vrr-flips-v3-0-84bec8993cd8@gmail.com

Changes in v3:
- 1/2: Record the vblank in the driver again, under event_lock, instead of
  reading the private vblank->last of DRM, which is written under another
  lock and can be ahead by one vblank (sashiko-bot). It is recorded at
  VUPDATE before anyone is woken up, only for displays with VRR, and where
  amdgpu_dm_commit_planes() sends the event itself.
- 1/2: That includes immediate flips. sashiko-bot expected a stall after one
  on an overlay, where the front porch might not end early. I could not
  reproduce it: none of 1200 ordinary flips after immediate ones on an
  overlay got stuck, and none of 1200 after those on the primary plane.
- 2/2: No change in the code, measured again.
- Link to v2: https://patch.msgid.link/20261227-amdgpu-vrr-flips-v2-0-973f2eac8335@gmail.com

Changes in v2, all for defects that sashiko-bot found:
- 1/2: Take the last vblank that DRM has counted instead of recording one
  in the interrupt handler. It is known before anyone who waits for that
  vblank is woken up, also when amdgpu_dm_commit_planes() sends the flip
  event itself, and it needs no additional register reads.
- 1/2: Drop the KUnit test. It compared two error codes and did not link
  as a module, and what it tested is gone.
- 2/2: Keep v_total_max of an inserted frame from getting one line below
  v_total_min by rounding, and test that.
- 2/2: Export the functions that the KUnit test calls, so that it links
  with CONFIG_DRM_AMD_DC_KUNIT_TEST=m.
- Link to v1: https://patch.msgid.link/20261226-amdgpu-vrr-flips-v1-0-7e801f9b0810@gmail.com

To: Alex Deucher <alexander.deucher@amd.com>
To: Christian König <christian.koenig@amd.com>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Harry Wentland <harry.wentland@amd.com>
To: Leo Li <sunpeng.li@amd.com>
To: Rodrigo Siqueira <siqueira@igalia.com>
To: "Mario Limonciello (AMD)" <superm1@kernel.org>
To: Matthew Schwartz <matthew.schwartz@linux.dev>
Cc: amd-gfx@lists.freedesktop.org
Cc: dri-devel@lists.freedesktop.org

---
Dmitry Bakhmatov (3):
      drm/amdgpu: Don't cut the scanout position to 13 bits
      drm/amd/display: Restore flip throttling with VRR on DCN
      drm/amd/display: Let a flip end a BTR frame early

 drivers/gpu/drm/amd/amdgpu/amdgpu_display.c        |  8 +--
 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c  | 82 +++++++++++++++++++++-
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_crtc.c |  4 ++
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  |  8 +++
 .../amd/display/amdgpu_dm/amdgpu_dm_irq_params.h   |  4 ++
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 58 +++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    | 18 +++--
 7 files changed, 171 insertions(+), 11 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-amdgpu-vrr-flips-e88216abfacd

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

