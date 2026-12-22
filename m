From: Wais Abawi <info@algorism.eu>
Subject: [meta-oe][scarthgap][PATCH 0/2] opencv: fix CVE-2026-135290 and
 CVE-2026-137083
Date: Tue, 22 Dec 2026 22:55:51 +0100
Message-Id: <20261222-opencv-cve-scarthgap-b4-v1-0-15658e8b6a40@algorism.eu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOjxKmsC/z3MQQrDIBBA0auEWXegGUwpvYq40OkksVAVtVIIu
 XtNC12+xf8bFMleCtyGDbI0X3wMHeNpAF5tWAT9vRvoTJeRiDAmCdyQm2Bhm+u62IROoeP5SpO
 zSomCXqcss39/z9r8XF7uIVyPnX5KtRjF6P/EwL5/AISiAyCPAAAA
X-Change-ID: 20261222-opencv-cve-scarthgap-b4-bcf825ba44e4
To: openembedded-devel@lists.openembedded.org
Cc: Anuj Mittal <anuj.mittal@oss.qualcomm.com>, 
 Wais Abawi <info@algorism.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976552; l=1705;
 i=info@algorism.eu; s=20261222; h=from:subject:message-id;
 bh=lT467E2u0eimPxizzmNVNdFr7Tpa57QMtGeFMlJ/yew=;
 b=EmN3qV0t8nVYUMwRpEmFEDadVhPdKG2kg7EjP/L9nVoa0vH4HMtKcIankUFQQvdSgc4VXFvS7
 yHlngTNYk5ECG6ShFicV8cjCyg9rmreMNHeKPSdKZAP28bi5JCrE+4/
X-Developer-Key: i=info@algorism.eu; a=ed25519;
 pk=/GXOawBxhobKhuFkVIiJsqVg3eMeboj4dpQmP4nWMfU=
X-Endpoint-Received: by B4 Relay for info@algorism.eu/20261222 with auth_id=1969
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport for scarthgap (opencv 4.9.0) of the two fixes sent for master
in "[meta-oe][PATCH 0/4] opencv, opencv4: fix CVE-2026-135290 and
CVE-2026-137083",
Message-ID: <20261222-opencv-cve-master-b4-v1-0-e6237c264c82@algorism.eu>

- CVE-2026-135290 (core, YAML parser, infinite loop): upstream 4.x
  PR #31041 (ede3313ae715). Applies with line offsets only.
- CVE-2026-137083 (videoio, built-in MJPEG encoder, out-of-bounds read):
  upstream 4.x PR #31094 (a85f8a0de94a). The code change is unchanged;
  the new test is placed at the end of the test file because the test it
  follows upstream does not exist in 4.9.0 (noted under "Backport
  Changes" in the patch).

No OpenCV release contains either fix, and scarthgap stays on 4.9.0, so
these patches are the only way to get the fixes there.

Testing: the recipe's patch stack plus the new patches applies with
patch --fuzz=0. OpenCV 4.9.0 was built with cmake for core, imgproc,
imgcodecs, videoio and ts on x86-64; the new upstream tests pass with the
fixes, and with the source fix reverted the YAML test hangs and the MJPEG
test fails. No bitbake build was done.

Signed-off-by: Wais Abawi <info@algorism.eu>
---
Wais Abawi (2):
      opencv: fix CVE-2026-135290
      opencv: fix CVE-2026-137083

 .../opencv/opencv/CVE-2026-135290.patch            | 55 ++++++++++++++
 .../opencv/opencv/CVE-2026-137083.patch            | 85 ++++++++++++++++++++++
 meta-oe/recipes-support/opencv/opencv_4.9.0.bb     |  2 +
 3 files changed, 142 insertions(+)
---
base-commit: 4cfdccb464215941c86909ed2539908d6e264adb
change-id: 20261222-opencv-cve-scarthgap-b4-bcf825ba44e4

Best regards,
--  
Wais Abawi <info@algorism.eu>

