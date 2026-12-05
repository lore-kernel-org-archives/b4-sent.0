From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH 0/2] drm/format-helper: Fix partial gray2 bytes
Date: Sat, 05 Dec 2026 17:16:07 +0800
Message-Id: <20261205-patch-drm-format-helper-gray2-v1-0-af4f170ed511@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXO2wqDMAyA4VeRXi9Myyq4Vxm7aGO0GWuVtO6A+
 O6z8/IP4UtWlUiYkrpWqxJ6ceIp7tGcKoXexpGA+72VrnXb6NrAbDN66CXAMEmwGTw9ZxIYxX4
 1tNgidRdnetOp3ZiFBv78/dv96LS4B2EuaNlwNhE4sRF9GZUf6F38c7kROCEcwrb9AE7sGYOtA
 AAA
X-Change-ID: 20261205-patch-drm-format-helper-gray2-6c6ce94b5d59
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 dri-devel@lists.freedesktop.org, 
 Marcus Folkesson <marcus.folkesson@gmail.com>, 
 Javier Martinez Canillas <javierm@redhat.com>, 
 =?utf-8?q?Jos=C3=A9_Exp=C3=B3sito?= <jose.exposito89@gmail.com>, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462173; l=1463;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=wuUCSXQo01tdeVkLy2ZjzGYgPUSKF0pbhDk065NqdbQ=;
 b=xaEnFhlz9UkYzqzmH998u1UJh+ToYKXl2vFQb408h0wZjMir8IlkMtAz4AH6gnlwrrbhK2NH7
 RPtGIN1WN6OBCH9lbks+ObyfCd+7nFf/YA6BxzQjEycVIsxMb0q/lBP
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a scanline ends in a partial byte, the XRGB8888-to-gray2 helper
puts the remaining pixels in the high bits. The ST7571 driver reads
those pixels from the low bits, which can display incorrect gray
levels during a damage update.

This series is based on drm-misc-fixes. Patch 1 fixes the packing bug
and applies cleanly to v6.18. Patch 2 adds KUnit regression tests
depending on patch 1 and can go through drm-misc-next once patch 1 is
available there.

An AI coding assistant identified the issue during a source audit and
helped prepare the fix, regression test, and changelogs.

Verified with kunit.py on arm64 QEMU (GCC 12.2) using
--kunitconfig=drivers/gpu/drm/tests (drm_format_helper_test, including
with CONFIG_KASAN=y): all 83 tests pass with the series, all four new
gray2 cases fail without patch 1, and the modified files (plus
st7571.o) build without W=1 warnings. Not tested on physical ST7571
hardware.

---
Pavee Zheng (2):
      drm/format-helper: Fix gray2 packing for partial bytes
      drm/tests: Add a gray2 partial-byte regression test

 drivers/gpu/drm/drm_format_helper.c            |  3 +-
 drivers/gpu/drm/tests/drm_format_helper_test.c | 78 ++++++++++++++++++++++++++
 2 files changed, 79 insertions(+), 2 deletions(-)
---
base-commit: d6c1a1ed42c251662be6091edf7960210facbfba
change-id: 20261205-patch-drm-format-helper-gray2-6c6ce94b5d59

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

