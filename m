From: Dmitry Bakhmatov <desmitry@gmail.com>
Subject: [PATCH v2 0/2] drm/amd/display: Flips that wait for the longest
 frame with VRR
Date: Sun, 27 Dec 2026 10:59:59 +0500
Message-Id: <20261227-amdgpu-vrr-flips-v2-0-973f2eac8335@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NOw6DMBAFr4K2zka2C+Kkyj0iCmOvYSN+ssEiQ
 tw9mPQpR5o3b4NIgSnCo9ggUOLI43CAuhRgWzM0hOwOBiVUKZUq0fSumRZMIaDveIpIWitZmto
 b6+CYTYE8r2fyVf04LvWb7Jw72Wg5zmP4nJ9JZu9PPkkUeCMtpL/XQkvxbHrD3dWOPVT7vn8Bn
 KPhm8IAAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798351200; l=2591;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=t6pkhfYZ1xMWG5z7VSOdNUoBi9+8t06dXf3qDuZKUKA=;
 b=zSn6yasH/BZEwwf887eQbhpkQhaKlz+QUwwL5FXVVsLtSTO4kP7TsnDRSbq0wvZFCPzZnqYWn
 +WAZeHYmftDBQQ3Mr/jfFzf0py2UfQwB5PdDS8EftFIf8lf4EnofLMG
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

 drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c  | 12 ++++-
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 58 ++++++++++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    | 18 +++++--
 3 files changed, 83 insertions(+), 5 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-amdgpu-vrr-flips-e88216abfacd

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

