From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.12.y 0/2] V3D scheduler timeout fix for 6.12.y
Date: Sat, 12 Dec 2026 16:27:44 +0000
Message-Id: <20261212-v3d-612-v1-0-7c9ae84142aa@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAB2HWsC/y2MywrCMBBFf6XM2qlmCsH4K+Iij6mNSCKZWpTSf
 zdRd/ceDmcF4RJZ4NStUHiJEnOqR+068JNNV8YY6gc6kFakCJchYF2ojmYgZ8mYUUO1H4XH+Pq
 WzqB7Rf0bLj8uT3djP7dMM50VRlds8lNDwinMOd+x8f0/D9v2ARPUczSbAAAA
X-Change-ID: 20261212-v3d-612-18932ba299f6
To: stable@vger.kernel.org
Cc: mcanal@igalia.com, mwen@igalia.com, itoral@igalia.com, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797092864; l=1266;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Pm7z6aJLmKmXYImk0+lCJuSOLRUBpjr89QCkTZQntS4=;
 b=Wli/rRATIeuA7TQ5Tt/9ayxMfOIfBohaPRKg82YNgrC9JqUGEOWjirXh7olG7ufQArvkVByp7
 6CVjoFBfB97BrWdM0ONtruV+IkOf5EJ3Bf5hvhrW+D7v8RhQ96K1ttw
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two upstream commits for CVE-2026-74638 on 6.12.y. V3D resets
globally, and with timeout handlers running concurrently a reset from
one queue can leave another queue's scheduler credits broken, which
hangs the GPU. Patch 2 gives all queues one ordered timeout workqueue;
patch 1 makes scheduler setup failures propagate, which patch 2
relies on. Both apply cleanly on v6.12.121.

Tested on v6.12.121: allmodconfig W=1 build (COMPILE_TEST, DRM_V3D=m)
of drivers/gpu/drm/v3d, base vs patched, no new warnings. Boots under
QEMU/KVM; the guest has no V3D device, so the timeout path itself is
build-only.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Maíra Canal (2):
      drm/v3d: Fix return if scheduler initialization fails
      drm/v3d: Serialize the scheduler timeout handlers

 drivers/gpu/drm/v3d/v3d_drv.h   | 6 ++++++
 drivers/gpu/drm/v3d/v3d_gem.c   | 3 ++-
 drivers/gpu/drm/v3d/v3d_sched.c | 9 ++++++++-
 3 files changed, 16 insertions(+), 2 deletions(-)
---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261212-v3d-612-18932ba299f6

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

