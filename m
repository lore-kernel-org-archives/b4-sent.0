From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:50:05 +0200
Subject: [PATCH] media: vicodec: check capture buffer size before decoding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-26-v1-1-1478f28569db@akamai.com>
X-B4-Tracking: v=1; b=H4sIAHysM2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyML3QJdIzNdw6Rkk7SUVHMDQ9NEJaDSgqLUtMwKsDHRsRB+cWlSVmp
 yCUivUm0tAMrnF9BoAAAA
X-Change-ID: 20261228-p-26-1bc4fde7015a
To: Hans Verkuil <hverkuil@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Dafna Hirschfeld <dafna3@gmail.com>
Cc: Mauro Carvalho Chehab <mchehab+samsung@kernel.org>, 
 linux-media@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548604; l=3488;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=1ItiP2if/CfJ5ps6koZ7ciyrmKHk66pflO6C304OZIg=;
 b=ec0nXX7yfdoaATNkfcFME12032ds8DvF1CXZPGcT/yXL36niVcySisC7ZSZuqAyvwAWoN5O4E
 nrony+eMwDoCKiUv2/X+sKoO/tAQijPi8VvunNfiWRW8iiRfsTlWITN
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stateful decoder updates the CAPTURE format from the first stream
header in vicodec_buf_queue(), even when CAPTURE buffers were already
allocated for a smaller format. start_streaming() then uses the larger
coded size, and v4l2_fwht_decode() writes a full frame past the end of
the small capture buffer. The stateless decoder reads the reference
buffer with the current coded size without checking its size either.

Before decoding, check that the destination buffer and, for stateless
P-frames, the reference buffer are large enough for the frame, and
fail the job otherwise.

Found with an AI-assisted code review.

Fixes: 3b15f68e19c2 ("media: vicodec: Add support for resolution change event.")
Fixes: 997deb811bf5 ("media: vicodec: Add support for stateless decoder.")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN kernel in QEMU with the stateful decoder reproducer; the stateless P-frame check was not exercised.
---
 drivers/media/test-drivers/vicodec/vicodec-core.c | 23 +++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/drivers/media/test-drivers/vicodec/vicodec-core.c b/drivers/media/test-drivers/vicodec/vicodec-core.c
index a6d12ab66a0f..00bc08e20655 100644
--- a/drivers/media/test-drivers/vicodec/vicodec-core.c
+++ b/drivers/media/test-drivers/vicodec/vicodec-core.c
@@ -252,6 +252,16 @@ static void update_state_from_header(struct vicodec_ctx *ctx)
 	ctx->state.quantization = ntohl(p_hdr->quantization);
 }
 
+/* Bytes written by v4l2_fwht_decode() for the current decoder state */
+static unsigned int vicodec_decoded_size(struct vicodec_ctx *ctx)
+{
+	const struct v4l2_fwht_pixfmt_info *info =
+		get_q_data(ctx, V4L2_BUF_TYPE_VIDEO_CAPTURE)->info;
+
+	return ctx->state.coded_width * ctx->state.coded_height *
+	       info->sizeimage_mult / info->sizeimage_div;
+}
+
 static int device_process(struct vicodec_ctx *ctx,
 			  struct vb2_v4l2_buffer *src_vb,
 			  struct vb2_v4l2_buffer *dst_vb)
@@ -291,6 +301,9 @@ static int device_process(struct vicodec_ctx *ctx,
 				return -EINVAL;
 			if (ref_vb2_buf->state == VB2_BUF_STATE_ERROR)
 				ret = -EINVAL;
+			if (vb2_plane_size(ref_vb2_buf, 0) <
+			    vicodec_decoded_size(ctx))
+				return -EINVAL;
 			ctx->state.ref_frame.buf =
 				vb2_plane_vaddr(ref_vb2_buf, 0);
 		} else {
@@ -322,6 +335,16 @@ static int device_process(struct vicodec_ctx *ctx,
 		if (comp_frame_size > ctx->comp_max_size)
 			return -EINVAL;
 		state->info = q_dst->info;
+		/*
+		 * The decoder writes a full coded_width x coded_height frame
+		 * from the state, but the CAPTURE buffers may have been
+		 * allocated for a smaller format before the coded size was
+		 * updated from a stream header. Do not decode into a buffer
+		 * that cannot hold the frame.
+		 */
+		if (vb2_plane_size(&dst_vb->vb2_buf, 0) <
+		    vicodec_decoded_size(ctx))
+			return -EINVAL;
 		ret = v4l2_fwht_decode(state, p_src, p_dst);
 		if (ret < 0)
 			return ret;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-26-1bc4fde7015a

Best regards,
--  
Shahak Morag <smorag@akamai.com>

