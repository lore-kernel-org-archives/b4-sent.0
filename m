From: Wais Abawi <info@algorism.eu>
Date: Tue, 22 Dec 2026 22:55:53 +0100
Subject: [meta-oe][scarthgap][PATCH 2/2] opencv: fix CVE-2026-137083
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opencv-cve-scarthgap-b4-v1-2-15658e8b6a40@algorism.eu>
References: <20261222-opencv-cve-scarthgap-b4-v1-0-15658e8b6a40@algorism.eu>
In-Reply-To: <20261222-opencv-cve-scarthgap-b4-v1-0-15658e8b6a40@algorism.eu>
To: openembedded-devel@lists.openembedded.org
Cc: Anuj Mittal <anuj.mittal@oss.qualcomm.com>, 
 Wais Abawi <info@algorism.eu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976552; l=5830;
 i=info@algorism.eu; s=20261222; h=from:subject:message-id;
 bh=4V1Q9qrI2IeFE2YeFciHzNx/kBdYTZcIHMCSFApe0Hs=;
 b=l9eJB7R8IsVSDcQDrw4/RBiIEtY8sFoRRuI6/1Nzkyls9P50TlmuDMFgkreLqp6gQ1al1O3Xk
 jgTOAFA0lSxD6H2s5jLw0zZfpPDjYpydkY+rN42UVmGXpPsXv+JWZXM
X-Developer-Key: i=info@algorism.eu; a=ed25519;
 pk=/GXOawBxhobKhuFkVIiJsqVg3eMeboj4dpQmP4nWMfU=
X-Endpoint-Received: by B4 Relay for info@algorism.eu/20261222 with auth_id=1969
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

OpenCV 3.0.0 through 4.14.0 and 5.0.0 through 5.1.0 contains an
out-of-bounds read in the built-in MJPEG encoder when writing grayscale
frames, due to incorrect level shifting in convertToYUV(). Pixel content
written as grayscale MJPEG video can trigger unchecked cat_table and
huff_dc_tab lookups, leaking adjacent memory into the output file or
crashing the process.

Backport the upstream fix [1] from PR #31094. The code change applies
unchanged; the new regression test is placed at the end of
test_video_io.cpp because the test it follows upstream is not in 4.9.0.

Reference:
https://nvd.nist.gov/vuln/detail/CVE-2026-137083

[1] https://github.com/opencv/opencv/commit/a85f8a0de94a0fbdb7d7fef51cb5132299cf35d1

Signed-off-by: Wais Abawi <info@algorism.eu>
---
 .../opencv/opencv/CVE-2026-137083.patch            | 85 ++++++++++++++++++++++
 meta-oe/recipes-support/opencv/opencv_4.9.0.bb     |  1 +
 2 files changed, 86 insertions(+)

diff --git a/meta-oe/recipes-support/opencv/opencv/CVE-2026-137083.patch b/meta-oe/recipes-support/opencv/opencv/CVE-2026-137083.patch
new file mode 100644
index 0000000000..1965cebaec
--- /dev/null
+++ b/meta-oe/recipes-support/opencv/opencv/CVE-2026-137083.patch
@@ -0,0 +1,85 @@
+From a85f8a0de94a0fbdb7d7fef51cb5132299cf35d1 Mon Sep 17 00:00:00 2001
+From: Pu Cheng <geekpupu@gmail.com>
+Date: Wed, 25 Nov 2026 11:48:42 +0800
+Subject: [PATCH] videoio: fix the scale of grayscale frames in the
+ built-in MJPEG encoder
+
+Merge pull request #31094 from GeekQAQ/fix-mjpeg-gray-scale
+
+Raised the tolerance from 10 to 16. The ARM64 difference comes from the encoder, not the decoder: the NEON DCT truncates the quantized coefficients where the scalar code rounds. For this frame the maximum error at quality 75, 90 and 100 is 11, 6 and 7 on AArch64 (under qemu) and 2 on x86. Without the fix the error is 255 at quality 75, so the test still fails on both.
+
+Backport Changes:
+- The new test is added at the end of test_video_io.cpp because the
+  test it follows upstream (Videoio_MJPEG.put_bits_no_heap_overflow)
+  is not in 4.9.0. Code change unchanged.
+
+CVE: CVE-2026-137083
+Upstream-Status: Backport [https://github.com/opencv/opencv/commit/a85f8a0de94a0fbdb7d7fef51cb5132299cf35d1]
+
+Signed-off-by: Wais Abawi <info@algorism.eu>
+---
+ modules/videoio/src/cap_mjpeg_encoder.cpp |  2 +-
+ modules/videoio/test/test_video_io.cpp    | 39 +++++++++++++++++++++++
+ 2 files changed, 40 insertions(+), 1 deletion(-)
+
+diff --git a/modules/videoio/src/cap_mjpeg_encoder.cpp b/modules/videoio/src/cap_mjpeg_encoder.cpp
+index 2e7452cf17..af23a511bf 100644
+--- a/modules/videoio/src/cap_mjpeg_encoder.cpp
++++ b/modules/videoio/src/cap_mjpeg_encoder.cpp
+@@ -1137,7 +1137,7 @@ inline void convertToYUV(int colorspace, int channels, int input_channels, short
+         for( i = 0; i < y_limit; i++, pix_data += step, Y_data += Y_step )
+         {
+             for( j = 0; j < x_limit; j++ )
+-                Y_data[j] = (short)(pix_data[j]*4 - 128*4);
++                Y_data[j] = (short)(pix_data[j] - 128);
+         }
+     }
+ }
+diff --git a/modules/videoio/test/test_video_io.cpp b/modules/videoio/test/test_video_io.cpp
+index 9c9cdddbff..f593a3647e 100644
+--- a/modules/videoio/test/test_video_io.cpp
++++ b/modules/videoio/test/test_video_io.cpp
+@@ -1009,4 +1009,43 @@ INSTANTIATE_TEST_CASE_P(videoio, videowriter_acceleration, testing::Combine(
+         testing::ValuesIn(hw_use_umat)
+ ));
+ 
++typedef testing::TestWithParam<int> Videoio_MJPEG_Gray;
++
++// Grayscale frames should be read back with the values that were written.
++TEST_P(Videoio_MJPEG_Gray, roundtrip)
++{
++    if (!videoio_registry::hasBackend(CAP_OPENCV_MJPEG))
++        throw SkipTestException("CAP_OPENCV_MJPEG is not available");
++
++    // 8 pixel wide stripes with large and small steps between neighbour 8x8 blocks
++    Mat frame(24, 32, CV_8UC1, Scalar::all(0));
++    frame.colRange(8, 16).setTo(Scalar::all(255));
++    frame.colRange(16, 24).setTo(Scalar::all(100));
++    frame.colRange(24, 32).setTo(Scalar::all(155));
++    frame(Rect(0, 0, 4, 4)).setTo(Scalar::all(255));
++
++    const std::string filename = cv::tempfile(".avi");
++    {
++        VideoWriter writer(filename, CAP_OPENCV_MJPEG, VideoWriter::fourcc('M', 'J', 'P', 'G'), 25.0, frame.size(), false);
++        ASSERT_TRUE(writer.isOpened());
++        ASSERT_TRUE(writer.set(VIDEOWRITER_PROP_QUALITY, GetParam()));
++        ASSERT_NO_THROW(writer.write(frame));
++    }
++
++    Mat decoded;
++    {
++        VideoCapture cap(filename, CAP_OPENCV_MJPEG);
++        ASSERT_TRUE(cap.isOpened());
++        ASSERT_TRUE(cap.read(decoded));
++    }
++    remove(filename.c_str());
++
++    ASSERT_EQ(frame.size(), decoded.size());
++    if (decoded.channels() == 3)
++        cvtColor(decoded, decoded, COLOR_BGR2GRAY);
++    EXPECT_LE(cvtest::norm(frame, decoded, NORM_INF), 16.0);
++}
++
++INSTANTIATE_TEST_CASE_P(/**/, Videoio_MJPEG_Gray, testing::Values(75, 90, 100));
++
+ } // namespace
diff --git a/meta-oe/recipes-support/opencv/opencv_4.9.0.bb b/meta-oe/recipes-support/opencv/opencv_4.9.0.bb
index 557879925e..8b72f5f54b 100644
--- a/meta-oe/recipes-support/opencv/opencv_4.9.0.bb
+++ b/meta-oe/recipes-support/opencv/opencv_4.9.0.bb
@@ -32,6 +32,7 @@ SRC_URI = "git://github.com/opencv/opencv.git;name=opencv;branch=4.x;protocol=ht
            file://0001-Make-ts-module-external.patch \
            file://0008-Do-not-embed-build-directory-in-binaries.patch \
            file://CVE-2026-135290.patch \
+           file://CVE-2026-137083.patch \
            "
 SRC_URI:append:riscv64 = " file://0001-Use-Os-to-compile-tinyxml2.cpp.patch;patchdir=contrib"
 

-- 
2.53.0

