From: Dmitry Bakhmatov <desmitry@gmail.com>
Subject: [PATCH 0/2] drm/amd/display: Flips that wait for the longest frame
 with VRR
Date: Sat, 26 Dec 2026 22:03:54 +0500
Message-Id: <20261226-amdgpu-vrr-flips-v1-0-7e801f9b0810@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMAyA4VeRnBdYcyjiqwwPtU01oq4kUwbiu
 6/bjt/h/08wVmGDrjlB+RCT51bhbg3EKWwjo6RqoDt5R+QxrGksOx6qmBcphty25HwYcogJala
 Us7x/y0f/t+3DzPH1/cB1fQB6QbzHdAAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798304635; l=1637;
 i=desmitry@gmail.com; s=20261226; h=from:subject:message-id;
 bh=kOSOzx+uF+BhZmrVquUVjD0SSba77Cou5bmeDed73dU=;
 b=XGMJYDbaHnkjvWZ2c7Mt1LXyffGQzm6o7Q+QIZj9BcM5bcRxPwZodZZgAX0IqlmSEGRHZw6oX
 AJ0xNdUFGW/Am5Iez+H5lvRLomopgpQ8eKVrjIQdTZZ0n1f3/+XUjdy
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

The KUnit tests of amdgpu_dm: the two new ones pass, and the same tests
pass and fail with and without the patches.

Not tested: other generations of DCN, DCE, external displays.

Investigated and written with the help of Claude Code (Opus 5.6 Max).

---
Dmitry Bakhmatov (2):
      drm/amd/display: Restore flip throttling with VRR on DCN
      drm/amd/display: Let a flip end a BTR frame early

 .../gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c  | 11 +++++
 .../display/amdgpu_dm/tests/amdgpu_dm_irq_test.c   | 34 +++++++++++++++
 .../amd/display/amdgpu_dm/tests/amdgpu_dm_test.c   | 48 ++++++++++++++++++++++
 .../drm/amd/display/modules/freesync/freesync.c    |  6 ++-
 4 files changed, 97 insertions(+), 2 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-amdgpu-vrr-flips-e88216abfacd

Best regards,
--  
Dmitry Bakhmatov <desmitry@gmail.com>

