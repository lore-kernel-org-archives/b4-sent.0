From: Joshua Horne <hornejd@etsu.edu>
Subject: [PATCH 0/2] drm/amd/display: stop advertising 64 bpp formats on
 DCE 11.0
Date: Sat, 12 Dec 2026 11:29:31 -0500
Message-Id: <20261212-dce11-64bpp-v1-0-ffb9ccb42dd4@etsu.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDVpq2lxFbGgHYwFTYtIxN0Vy
 7f4/4KIgTBCnV0Q8KBI65Ig8gzs1C0jMnLJILnUQnLNnEUhmFa996yqOm6cKpwtDaTCBxzo/G5
 N+zvu/Yx2exdw3w+1C/rMbwAAAA==
X-Change-ID: 20261206-dce11-64bpp-99a07d43dc87
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Nicholas Kazlauskas <nicholas.kazlauskas@amd.com>, 
 Mario Kleiner <mario.kleiner.de@gmail.com>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Joshua Horne <hornejd@etsu.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797093115; l=2245;
 i=hornejd@etsu.edu; s=20261109; h=from:subject:message-id;
 bh=pty39p8KNrcOdwWwPtScGmzRiFynlTW/mBWNKCIRbNo=;
 b=w8ttHZG/DJmiPbTgVFC9EvxNACUSR12SzTjXklNzJJb9o1W3koRALcphwAQlH1HDW3htaWRfW
 6DuSPfR2kD9C/OcxRUBP/0HQ5JipwPcj/dfAI+GZeq2Qz7ZWeIrayy0
X-Developer-Key: i=hornejd@etsu.edu; a=ed25519;
 pk=HNOtiwerBbrJhfhzLHLxj3GDsUH9udRXflqnaI8sQmQ=
X-Endpoint-Received: by B4 Relay for hornejd@etsu.edu/20261109 with auth_id=1469
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Carrizo (DCE 11.0), the 16 bpc unorm formats and fp16 are accepted by
KMS on the primary planes but scanned out with wrong colors, or as a
black screen for XRGB16161616F and ARGB16161616F. Userspace that picks
one of them gets a wrong picture. Changing the plane registers from
debugfs gave no correct output (details in patch 1), so this series
stops advertising the 64 bpp formats on DCE 11.0. The 8 and 10 bpc
formats are unchanged.

Patch 1 turns fp16 off in the DCE 11.0 plane cap. Patch 2 skips the
16 bpc unorm formats in amdgpu_dm_plane_get_plane_formats() when the
DCE version is 11.0, since dc_plane_cap has no field for them. The two
patches do not depend on each other. If a plane cap field for the
16 bpc unorm formats is preferred, I can redo patch 2 that way; it
would have to be set in every DCE and DCN resource file.

Tested on an A10-8700P (ASUS X555DA) with an eDP panel, on v7.4-rc3 with
the series applied: the primary planes list no 64 bpp format, AddFB2
refuses them, XRGB8888 output gives the same CRTC CRCs as before, and
the amdgpu_dm_plane KUnit tests and the plane init tests in amdgpu_dm
pass. The run had KASAN, lockdep and kmemleak enabled and showed no
reports from the code the series changes. All eight 64 bpp formats were
tested for colors before the series. Only display pipe 0 was driven; the
other pipes and Stoney are untested.

I used an AI coding assistant (Claude Code) for this series. It wrote
the code, the commit messages and a draft of this letter, and wrote
and ran the test scripts on my hardware. I reviewed the series and the
test results, and I am responsible for it.

---
Joshua Horne (2):
      drm/amd/display: stop advertising fp16 on DCE 11.0
      drm/amd/display: do not advertise 16 bpc unorm formats on DCE 11.0

 .../drm/amd/display/amdgpu_dm/amdgpu_dm_plane.c    | 12 ++++++++---
 .../drm/amd/display/amdgpu_dm/amdgpu_dm_plane.h    |  3 ++-
 .../display/amdgpu_dm/tests/amdgpu_dm_plane_test.c | 24 +++++++++++++++-------
 .../display/dc/resource/dce110/dce110_resource.c   |  2 +-
 4 files changed, 29 insertions(+), 12 deletions(-)
---
base-commit: 64181d5f84b51a3f80b7667ae468891de18a5eb9
change-id: 20261206-dce11-64bpp-99a07d43dc87

