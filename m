From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Subject: [PATCH 0/2] drm/dp_mst: Bound the size of remote I2C sideband
 requests
Date: Tue, 22 Dec 2026 23:19:43 +0300
Message-Id: <20261222-dp-mst-i2c-len-v1-0-1566eb2224e5@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MUQpAQBAG4KtM/7MpO+JhryIPrMEUS7uSkrsr3
 wG+B1mTaYanB0kvy7ZHeHIFISx9nJVthCdIKY0TER4P3vLJJoFXjSxDqGqZXBmqBgXhSDrZ/Yd
 t974fC7zHFmAAAAA=
X-Change-ID: 20261222-dp-mst-i2c-len-2bc352f10c36
To: Lyude Paul <lyude@redhat.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Sam McNally <sammc@chromium.org>, Imre Deak <imre.deak@intel.com>, 
 Wayne Lin <Wayne.Lin@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797970802; l=1467;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=vmja/YqXqXUvN45MbG3d47X8j01gIbrJDf+HR8/CMXY=;
 b=RjtQMrk7G0AVfBE5aS51C+TZVhMtLm1oB6vXe61LVAvm1B8BDXIyOWf1V3jUnGKww9q0L8mip
 WZZpLJ0snO2DwzeLIYy4r3w7NG0TG8YGw/vjFGhvQN/OkrH6fh1MNGO
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_dp_mst_i2c_xfer() accepts remote I2C requests that don't fit in the
256 byte sideband message buffer, and drm_dp_encode_sideband_req() then
writes past the end of it. Patch 1 adds the missing size checks and
patch 2 adds KUnit tests for them.

This doesn't depend on my series "drm/dp: Reject 10-bit addresses and
SMBus block reads on DP I2C adapters" from earlier today and applies
with or without it.

Not tested on MST hardware, I have none. Tested with the drm KUnit tests
on UML (639/639), also under KASAN. With the checks from patch 1
reverted, both new tests fail. A reproducer is available on request.

The series is based on amd-staging-drm-next and applies to
drm-misc-next and mainline.

AI note: prepared with help from Claude (claude-opus-5-5); reviewed
and tested by me.

---
Eren Özen (2):
      drm/dp_mst: Bound the size of remote I2C sideband requests
      drm/tests: Add KUnit tests for the MST remote I2C request limits

 drivers/gpu/drm/display/drm_dp_mst_topology.c      | 29 +++++++++---
 .../gpu/drm/display/drm_dp_mst_topology_internal.h |  5 ++
 drivers/gpu/drm/tests/drm_dp_mst_helper_test.c     | 55 ++++++++++++++++++++++
 include/drm/display/drm_dp_mst_helper.h            |  3 +-
 4 files changed, 85 insertions(+), 7 deletions(-)
---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261222-dp-mst-i2c-len-2bc352f10c36

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

