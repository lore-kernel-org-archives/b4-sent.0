From: Sidharth Saha <ssaha2000@gmail.com>
Subject: [PATCH v2 0/5] drm/vkms: Add KUnit tests for packed RGB format
 conversions
Date: Mon, 21 Dec 2026 14:53:16 -0700
Message-Id: <20261221-rgb565-test-v2-0-f6826e52c6f8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NwQ6CMBAFf4Xs2RraQrWe/A/DoZQtbCJU20o0h
 H+34sGLx5nkzVsgYiCMcCoWCDhTJD9lELsC7GCmHhl1mUGUQnHOFQt9W6uaJYyJye7otJVWtxI
 hL24BHT232qX5csD7I0fTTw4Ukw+v7XHmH/s/PnNWMnFwlbbcGKWrcz8auu6tH6FZ1/UNEpBzA
 bsAAAA=
X-Change-ID: 20261116-rgb565-test-3d8f9c3c9b3e
To: Louis Chauvet <louis.chauvet@bootlin.com>, 
 Haneen Mohammed <hamohammed.sa@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Melissa Wen <melissa.srw@gmail.com>, Oarora Etimis <oaroraetimis@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Sidharth Saha <ssaha2000@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797889998; l=2179;
 i=ssaha2000@gmail.com; s=20261116; h=from:subject:message-id;
 bh=hrMjNaTbddL9NrKc3xcQcAJ4fgNmPquKi9my/zTvx14=;
 b=ihe+HWuI6CDDdoDkLW12mB3Gm2Lepyqz690chAAJpLB9f0yWeS8dX98RdsVXcx88DMxl7feN0
 kDxbbUP94R6CQkl/ibv3CSn30zxRuXELyGEJicOe5Ttimvt8y8BS6Mr
X-Developer-Key: i=ssaha2000@gmail.com; a=ed25519;
 pk=wMWW9xOklVZkO7Yh4yIXvhVVRs/3ROsqgjTt8XBGybI=
X-Endpoint-Received: by B4 Relay for ssaha2000@gmail.com/20261116 with auth_id=1541
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds KUnit tests for the packed RGB pixel format conversions
touched by Matheus's series "drm/vkms: support more formats and fix
RGB565 regression", now in drm-misc-next as 13d8b253a899..9d3951739d71.

The RGB565 writeback rounding restored by 13d8b253a899 ("drm/vkms: make
argb_u16_to_RGB565 round resulting values") was lost once before in a
refactor. These tests are meant to keep it, and the new RGB332, BGR233
and BGR565 conversions, from regressing.

Each test is table-driven, with expected values computed by hand. All
cases pass on drm-misc-next, and the vkms KUnit suite builds and passes
after each patch.

An AI assistant (Claude Code) helped prepare v2: rebasing, resolving
the resulting conflicts, checking the Sashiko findings and drafting
this cover letter.

Signed-off-by: Sidharth Saha <ssaha2000@gmail.com>
---
Changes in v2:
- Rebase onto drm-misc-next now that Matheus's series is merged, and
  drop the dependency on it.
- Fix the Signed-off-by address, which was a GitHub noreply address.
- Patch 1: keep the {} terminator in vkms_format_test_cases[], so
  patches 1-4 no longer read past the end of the array (Sashiko).
- Patch 3: drop the duplicate argb_u16_to_RGB565() and
  argb_u16_to_BGR565() prototypes in vkms_formats.h (Sashiko).
- Link to v1: https://patch.msgid.link/20261116-rgb565-test-v1-0-27f49c1aa694@gmail.com

---
Sidharth Saha (5):
      drm/vkms: Add KUnit test for RGB565 writeback conversion
      drm/vkms: Add KUnit test for BGR565 writeback conversion
      drm/vkms: Add KUnit tests for RGB332 and BGR233 read conversion
      drm/vkms: Add KUnit tests for RGB332 and BGR233 writeback conversion
      drm/vkms: Add KUnit tests for RGB565 and BGR565 read conversion

 drivers/gpu/drm/vkms/tests/vkms_format_test.c | 202 ++++++++++++++++++++++++++
 drivers/gpu/drm/vkms/vkms_formats.c           |  24 ++-
 drivers/gpu/drm/vkms/vkms_formats.h           |   8 +
 3 files changed, 226 insertions(+), 8 deletions(-)
---
base-commit: 1223ebe9604b2eca5d8f56c15a239b03ae332a83
change-id: 20261116-rgb565-test-3d8f9c3c9b3e

Best regards,
--  
Sidharth Saha <ssaha2000@gmail.com>

