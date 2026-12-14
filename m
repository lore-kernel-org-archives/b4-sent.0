From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 14 Dec 2026 15:02:45 -0600
Subject: [PATCH] media: meson-ge2d: Limit bytesperline to avoid sizeimage
 overflow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2265-v1-1-0f12a5c627a2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHRZIGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3eyk0nTdHCMjM1PdlNRkQ2NzQwtLI6NEJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAAtwpaxuAAAA
X-Change-ID: 20261214-kbug-l2265-dec13718922a
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Hans Verkuil <hverkuil@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 linux-media@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797282165; l=3518;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=B1IqG7sCcuZZA7IueEe7054uNJEqlK+3R1+cR5pi90k=;
 b=r3WN+iUuXCT/QVmtpxSU7QBVCpzgCesFBrgeypia9vQeqhFdvUNnYOTpcsE/LXpFVn4u3DBqJ
 E/lu0LBYoDNB2V7OkXzu05DZ6ykEd5tvX2fjfgx2qQPA7g3BAm0HOxP
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TRY_FMT/S_FMT accept any bytesperline from user space and compute
sizeimage as height * bytesperline in 32 bits. With a large stride the
product wraps, so the vb2 plane is allocated much smaller than the area
described by the stride and height programmed into the GE2D, which then
reads or writes past the end of the buffer.

Limit bytesperline on both queues to what the stride register can hold
and to the largest value whose product with the height fits sizeimage,
and round it up to the 8 byte unit the stride is programmed in.

Found by a static analysis tool.

Fixes: 59a635327ca7 ("media: meson: Add M2M driver for the Amlogic GE2D Accelerator Unit")
Cc: stable@vger.kernel.org
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/platform/amlogic/meson-ge2d/ge2d.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/platform/amlogic/meson-ge2d/ge2d.c | 24 ++++++++++++++++++++----
 1 file changed, 20 insertions(+), 4 deletions(-)

diff --git a/drivers/media/platform/amlogic/meson-ge2d/ge2d.c b/drivers/media/platform/amlogic/meson-ge2d/ge2d.c
index c5dc03905ce0..efbfbf3d00f9 100644
--- a/drivers/media/platform/amlogic/meson-ge2d/ge2d.c
+++ b/drivers/media/platform/amlogic/meson-ge2d/ge2d.c
@@ -35,6 +35,7 @@
 
 #define MAX_WIDTH	8191
 #define MAX_HEIGHT	8191
+#define MAX_STRIDE	(FIELD_MAX(GE2D_STRIDE_SIZE) * 8)
 
 /*
  * Missing features:
@@ -560,6 +561,20 @@ static int vidioc_s_selection(struct file *file, void *priv,
 	return ret;
 }
 
+/*
+ * The stride is programmed in units of 8 bytes and sizeimage must be able to
+ * hold height lines of it.
+ */
+static u32 ge2d_stride(u32 stride, const struct ge2d_fmt *fmt, u32 width,
+		       u32 height)
+{
+	u32 min_stride = ALIGN((width * fmt->depth) >> 3, 8);
+	u32 max_stride = round_down(min(MAX_STRIDE, U32_MAX / max(height, 1U)),
+				    8);
+
+	return ALIGN(clamp(stride, min_stride, max_stride), 8);
+}
+
 static void vidioc_setup_cap_fmt(struct ge2d_ctx *ctx, struct v4l2_pix_format *f)
 {
 	struct ge2d_frame *frm_out = get_frame(ctx, V4L2_BUF_TYPE_VIDEO_OUTPUT);
@@ -582,8 +597,8 @@ static int vidioc_try_fmt_cap(struct file *file, void *priv, struct v4l2_format
 
 	fmt_cap.pixelformat = fmt->fourcc;
 
-	fmt_cap.bytesperline = max(f->fmt.pix.bytesperline,
-				   ALIGN((fmt_cap.width * fmt->depth) >> 3, 8));
+	fmt_cap.bytesperline = ge2d_stride(f->fmt.pix.bytesperline, fmt,
+					   fmt_cap.width, fmt_cap.height);
 
 	fmt_cap.sizeimage = max(f->fmt.pix.sizeimage,
 				fmt_cap.height * fmt_cap.bytesperline);
@@ -654,8 +669,9 @@ static int vidioc_try_fmt_out(struct file *file, void *priv, struct v4l2_format
 	if (f->fmt.pix.height > MAX_HEIGHT)
 		f->fmt.pix.height = MAX_HEIGHT;
 
-	f->fmt.pix.bytesperline = max(f->fmt.pix.bytesperline,
-				      ALIGN((f->fmt.pix.width * fmt->depth) >> 3, 8));
+	f->fmt.pix.bytesperline = ge2d_stride(f->fmt.pix.bytesperline, fmt,
+					      f->fmt.pix.width,
+					      f->fmt.pix.height);
 
 	f->fmt.pix.sizeimage = max(f->fmt.pix.sizeimage,
 				   f->fmt.pix.height * f->fmt.pix.bytesperline);

---
base-commit: 8fd1cd28e9f96e85d2381a046ba2519dbd46c606
change-id: 20261214-kbug-l2265-dec13718922a

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

