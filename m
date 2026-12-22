From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Subject: [PATCH 0/4] drm/dp: Reject 10-bit addresses and SMBus block reads
 on DP I2C adapters
Date: Tue, 22 Dec 2026 21:48:49 +0300
Message-Id: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqEMAwF0KuEvzbQRpg6vYq4qDXOZKPSigji3
 QXfAd6FqsW0ItKFoodVWxdE8g0h/9PyU7YJkSBOPl5EeNrYJLN3o+3chW9I2YVZuhYNYSs62/l
 2/XDfD322udBeAAAA
X-Change-ID: 20261222-dp-i2c-10bit-8797ac07f283
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Thierry Reding <treding@nvidia.com>, 
 Alex Deucher <alexander.deucher@amd.com>
Cc: Tom Chung <chiahsuan.chung@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-i2c@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797965332; l=1856;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=7XdFg62uwB+jt41lmtzo5+qWfTQYhbhBz0ejkpfTkfI=;
 b=HgQzHCIDcQysW9B7RsuU2eymd1pQP8RaQPNyJZ3DjToR4E9e5WaQpXxOD3tbMzq3L4ru4SA/6
 ny4BztLGAPKBGUx52CKqCpzLm1FNAEO6ZkSQ6EDeKAZbviFUqtY4QBc
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DP AUX and MST I2C adapters report I2C_FUNC_10BIT_ADDR, but their
transfer functions ignore I2C_M_TEN and don't check the address.
Patches 1 and 2 drop the flag and reject 10-bit messages and addresses
above 0x7f. Both adapters also report SMBus block reads, which they
can't do. Patch 3 drops those flags and rejects I2C_M_RECV_LEN
messages. Patch 4 adds KUnit tests for the AUX adapter.

Tom, on amd-staging-drm-next, amdgpu_dm_i2c_xfer() passes DDC transfers for
DP sinks to the AUX adapter before your check in "drm/amd/display: Reject
10-bit and out-of-range i2c addresses". Patch 1 covers that path.

Without patches 1 and 3, all new tests except the 7-bit one fail.
Patch 2 is only build-tested. I have no MST hardware.

gma500's cdv_intel_dp.c has its own copy of the old DP AUX I2C code
with the same problems. I left it alone.

The series is based on amd-staging-drm-next and applies to drm-misc-next.
Tested with the drm KUnit tests on UML (642/642), not on hardware.

AI note: prepared with help from Claude (claude-opus-5-5); reviewed
and tested by me.

---
Eren Özen (4):
      drm/dp: Reject 10-bit and out-of-range I2C-over-AUX addresses
      drm/dp_mst: Reject 10-bit and out-of-range I2C addresses
      drm/dp: Reject SMBus block reads on the DP and MST I2C adapters
      drm/tests: Add KUnit tests for the DP AUX I2C adapter

 drivers/gpu/drm/display/drm_dp_helper.c       |  12 ++-
 drivers/gpu/drm/display/drm_dp_mst_topology.c |  14 +--
 drivers/gpu/drm/tests/Makefile                |   1 +
 drivers/gpu/drm/tests/drm_dp_helper_test.c    | 120 ++++++++++++++++++++++++++
 4 files changed, 138 insertions(+), 9 deletions(-)
---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261222-dp-i2c-10bit-8797ac07f283

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

