From: Dmitry Bakhmatov <desmitry@gmail.com>
Subject: [PATCH v3 0/2] drm/amd/display: Flips that wait for the longest
 frame with VRR
Date: Sun, 27 Dec 2026 12:23:54 +0500
Message-Id: <20261227-amdgpu-vrr-flips-v3-0-84bec8993cd8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33NTQ6DIBCG4asY1qWBIVXsqvdoukAclMa/gJI2x
 rsX7MZF0+WbfPPMSjw6i55cs5U4DNbbcYghThnRrRoapLaOTYBBzgFyqvq6mRYanKOms5OnKCX
 wXFVG6ZrEs8mhsa+dvD++7ZfqiXpOTlq01s+je+8/A0+7P3zglNECJeOmrJjk7Nb0ynZnPfYk8
 QGOQPEDgAiUhTCASkshLkdg27YPv/Oa4gMBAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798356235; l=3464;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=plyMoDeBwC+ixGcPt4M0Pd1HcELyfWuH+02+zQ9JX+8=;
 b=eTtoa+M3iX66OJ158S77l6gSIqiibDizucHfGNApVdN0ulRZ/zymNY+nkbY6+qjvfRZB96AWl
 +Rg26xhPsK7Bl+gMNXiXqdoAyOXBM0+ySsMZvYWt3x7PAVQz4Mh0bFK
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

Tested with 7.4.0 on a Lenovo XiaoXin Pro 14 (83LR, Radeon 880M, DCN 3.5,
eDP 2880x1800, 30-120 Hz). A small program is the DRM master, flips
between black buffers at given moments and compares the timestamps of the
flip events. It can be shared.

The cases that the review of v1 asked about were tested as well: a flip
right after the first one after a pause, around the flip that switches VRR
on, and on the event of a vblank. None of 4000 flips got stuck.

KUnit tests of amdgpu_dm: the new one passes, the others pass and fail with
and without the patches alike. Built as modules, they link.

Not tested: other generations of DCN, DCE, external displays.

Investigated and written with the help of Claude Code (Opus 5.6 Max).

---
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

---
Dmitry Bakhmatov (2):
      drm/amd/display: Restore flip throttling with VRR on DCN
      drm/amd/display: Let a flip end a BTR frame early

 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c  | 13 +++++
 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  | 16 ++++++
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 58 ++++++++++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    | 18 +++++--
 4 files changed, 101 insertions(+), 4 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-amdgpu-vrr-flips-e88216abfacd

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

