From: Wais Abawi <info@algorism.eu>
Subject: [meta-oe][PATCH 0/4] opencv, opencv4: fix CVE-2026-135290 and
 CVE-2026-137083
Date: Tue, 22 Dec 2026 22:55:28 +0100
Message-Id: <20261222-opencv-cve-master-b4-v1-0-e6237c264c82@algorism.eu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANDxKmsC/yXMQQrCMBBG4auUWTuQDhLBq5QukumvRmhSkhiE0
 rsbdfkt3tupIAcUug47ZbRQQood42kgfbh4B4elm8SIHUWE04aojbWBV1cqMvszm4suzllVbw3
 1dMu4hfdvO81/l5d/Quv3Na2ojhNmOo4PCoq21IEAAAA=
X-Change-ID: 20261222-opencv-cve-master-b4-07cdaa6ccb60
To: openembedded-devel@lists.openembedded.org
Cc: Khem Raj <khem.raj@oss.qualcomm.com>, Wais Abawi <info@algorism.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976528; l=2508;
 i=info@algorism.eu; s=20261222; h=from:subject:message-id;
 bh=ggaO7Cb79gilqCXzsFix1xasWKS6oOqGsVpYs7+ten8=;
 b=L+Y3Yfx6e8e0EGDvaAHsCzRWiaKtdWgKFiwj77JKHp3CEmY1yO34TMEh3Fi81L91SWaG9qWEU
 xpD/iwauRNMBbAbAhvw4gCGS1qkHJTuHoPvnNdOXNMOkKbCkPw3wg74
X-Developer-Key: i=info@algorism.eu; a=ed25519;
 pk=/GXOawBxhobKhuFkVIiJsqVg3eMeboj4dpQmP4nWMfU=
X-Endpoint-Received: by B4 Relay for info@algorism.eu/20261222 with auth_id=1969
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two OpenCV CVEs from November 2026 on master, in both
recipes: opencv (5.1.0) and opencv4 (4.14.0). One CVE per commit.

- CVE-2026-135290 (core, YAML parser, infinite loop): fixed upstream on
  4.x by PR #31041 (ede3313ae715). It is not merged into OpenCV 5.x yet,
  so the opencv 5.1.0 patch is the 4.x commit; it applies with line
  offsets only.
- CVE-2026-137083 (videoio, built-in MJPEG encoder, out-of-bounds read):
  fixed on 4.x by PR #31094 (a85f8a0de94a) and on 5.x by PR #31525
  (85fbc2083737). Each recipe takes the commit from its own branch.

No OpenCV release contains either fix yet. The latest releases are
4.14.0 and 5.1.0, which master already has, so an upgrade is not an
option today. The patches can be dropped with the upgrade to 4.15.0 and
to the next 5.x release.

Stable branches with an affected OpenCV version:
- blacksail: opencv 4.14.0 (the opencv4 patches here apply unchanged)
- wrynose: opencv 4.13.0
- scarthgap: opencv 4.9.0
whinlatter (4.12.0) and walnascar (4.11.0) are affected as well but are
EOL.

A backport of the two opencv patches for scarthgap is sent alongside
this series as [meta-oe][scarthgap][PATCH]. Backports for blacksail and
wrynose can follow once this is in master.

Testing: each patch stack (all SRC_URI patches in order, then the new
ones) applies with patch --fuzz=0. OpenCV was built with cmake for core,
imgproc, imgcodecs, videoio and ts on x86-64, and the new upstream tests
(Core_InputOutput.FileStorage_YAML_dash_line_after_first_document and
Videoio_MJPEG_Gray.roundtrip/*) pass with the fixes and fail without
them. No bitbake build was done.

Signed-off-by: Wais Abawi <info@algorism.eu>
---
Wais Abawi (4):
      opencv: fix CVE-2026-135290
      opencv: fix CVE-2026-137083
      opencv4: fix CVE-2026-135290
      opencv4: fix CVE-2026-137083

 .../opencv/opencv/CVE-2026-135290.patch            | 59 ++++++++++++++
 .../opencv/opencv/CVE-2026-137083.patch            | 90 ++++++++++++++++++++++
 .../opencv/opencv4/CVE-2026-135290.patch           | 55 +++++++++++++
 .../opencv/opencv4/CVE-2026-137083.patch           | 80 +++++++++++++++++++
 meta-oe/recipes-support/opencv/opencv4_4.14.0.bb   |  2 +
 meta-oe/recipes-support/opencv/opencv_5.1.0.bb     |  2 +
 6 files changed, 288 insertions(+)
---
base-commit: 05bc2d66d5f3b3dd1121b299bbc596dea2a47e73
change-id: 20261222-opencv-cve-master-b4-07cdaa6ccb60

Best regards,
--  
Wais Abawi <info@algorism.eu>

