From: Sidharth Saha <ssaha2000@gmail.com>
Subject: [PATCH v3 0/3] drm/vkms: Add KUnit tests for packed RGB format
 conversions
Date: Fri, 25 Dec 2026 16:16:29 -0700
Message-Id: <20261225-rgb565-test-v3-0-9415d61c3173@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBQFr0K6tob+QqWuvIdxUcovNBHQtjYaw
 t0tuEATl/OSmTcRj86iJ8dsIg6j9XYcEvBdRnSnhhapbRITyEEwxgR1bV2Kkgb0gfKmMlJzLWu
 OJBk3h8Y+19r58mGH90eKhm3srA+je62PkS3r/3hkNKdwMIXUTCkhi1PbK3vd67EnSyfC5gKwX
 xeSa0QFAkvQwlTf7jzPb0A2Pp/3AAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798240609; l=2742;
 i=ssaha2000@gmail.com; s=20261116; h=from:subject:message-id;
 bh=DZyPl0QmUm/rl3/x6I6nWQKw21yoowGBX3qvMtoV2lY=;
 b=+4evcwjzQRp8NykWyfLmIkdsNXm7W8xzp8oduZK6oQ2dRrz6l/NGMyuVQuwWWVtWuESyhHf3X
 q9afJFJvm3zDyGuVZDLlBTT3h96S9yazSTAqrVOm6hz0sPcgm4GyraP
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

There is one table-driven test per converter signature: packed write,
u8 read and __le16 read. Each row names its converter, so a new format
only needs new rows. Expected values are computed by hand. All cases
pass on drm-misc-next, and the suite builds and passes after each patch.

An AI assistant (Claude Code) helped prepare v3: converting the v2 test
values into the new tables, splitting and rebasing the series, fixing
whitespace, and drafting the commit messages and this cover letter. I
wrote the test structures and functions.

Signed-off-by: Sidharth Saha <ssaha2000@gmail.com>
---
Changes in v3:
- Restructure the tests as suggested by Oarora: one table-driven test
  per converter signature, with the converter in each row and the
  format in the case name (e.g. "RGB565/red-only").
- Use KUNIT_ARRAY_PARAM_DESC() instead of per-table description
  functions.
- Fold the five patches into three, one per signature.
- Rebase onto current drm-misc-next.
- Link to v2: https://patch.msgid.link/20261221-rgb565-test-v2-0-f6826e52c6f8@gmail.com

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
Sidharth Saha (3):
      drm/vkms: Add KUnit tests for packed RGB writeback conversions
      drm/vkms: Add KUnit tests for RGB332 and BGR233 read conversions
      drm/vkms: Add KUnit tests for RGB565 and BGR565 read conversions

 drivers/gpu/drm/vkms/tests/vkms_format_test.c | 170 ++++++++++++++++++++++++++
 drivers/gpu/drm/vkms/vkms_formats.c           |  24 ++--
 drivers/gpu/drm/vkms/vkms_formats.h           |   8 ++
 3 files changed, 194 insertions(+), 8 deletions(-)
---
base-commit: 5eb3613c6c87bfb44d8c5758d021aee28320622b
change-id: 20261116-rgb565-test-3d8f9c3c9b3e

Best regards,
--  
Sidharth Saha <ssaha2000@gmail.com>

