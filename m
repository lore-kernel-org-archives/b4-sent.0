From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:47:11 +0200
Subject: [PATCH v2] media: vicodec: do not decode past the end of the
 capture buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-26-v2-1-2e0ddd93b08e@akamai.com>
X-B4-Tracking: v=1; b=H4sIAG4ZNWsC/zWNzQqDMBAGX0X23BSz+NuT71E8xGSt26KRxIYW8
 d0blbKngflmV/DkmDzckhUcBfZspwh4SUAPanqQYBMZMMVCIlZiFlgI2emsN1SmMlcQ1dlRz58
 jc29P9u/uSXrZt7sxsF+s+x5/gty9f7I+k0GKeFlZ9VjlRW26Rr3UqPiq7Qjttm0/FLIqhKsAA
 AA=
X-Change-ID: 20261228-p-26-1bc4fde7015a
To: Hans Verkuil <hverkuil@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Dafna Hirschfeld <dafna3@gmail.com>
Cc: Mauro Carvalho Chehab <mchehab+samsung@kernel.org>, 
 linux-media@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642030; l=5567;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=XkuCfHCV3qVR4Uck9QmV1clHFqNMEVgMpJSPOw0nt0U=;
 b=2foXuL2mIzHh1ySD2frSArRsnMuDibMObE4r9GSKKwXzHxifc5XFz2LdHa4ISofVwZi3hIWJa
 1VLLbpMYIQBA5kHg6RBx41iafQeKZSz6au4N8woyKVM+aa0keOMkHQB
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stateful decoder can write past the end of the CAPTURE buffer and of
its own reference frame:

- vicodec_buf_queue() updates the CAPTURE format from the first stream
  header, even when CAPTURE buffers were already allocated for a smaller
  format. start_streaming() then uses the larger coded size.

- S_FMT(CAPTURE) can set a coded size that is smaller than the visible
  size, but v4l2_fwht_decode() writes the whole visible size.

- vicodec_buf_queue() also updates the format if CAPTURE is already
  streaming and an OUTPUT buffer was queued before STREAMON(OUTPUT).
  device_process() then decodes with the new pixel format, while the
  stride and the reference frame still belong to the old one.

Decode with the pixel format that start_streaming() used, and fail the
job if the visible size is larger than the coded size or if the CAPTURE
buffer is too small for the frame. Set the payload from the same format.

Found with an AI-assisted code review. The fix and this message were
written with AI assistance.

Fixes: 3b15f68e19c2 ("media: vicodec: Add support for resolution change event.")
Fixes: efec9c815e5d ("media: vicodec: pass on enc output format to capture side")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM). All three cases
crash the kernel without the patch, and v1 stops only the first one. With
v2 the first two get an error buffer, and the third is decoded in the
format that the buffers were allocated for. Four frames in 24 raw formats
and 3 sizes, encoded and decoded with vicodec, give the same data as
without the patch, also after STREAMOFF, STREAMON and QBUF on OUTPUT.
v4l2-compliance was not run.

One thing changes in the third case: the pixel format from the new header
is now used only after CAPTURE is restarted, although VIDIOC_G_FMT returns
it at once, as before. Until then NV12 buffers keep getting NV12, where
the old code went on in YU12, and a header with another chroma
subsampling, number of components or pixel encoding gives error buffers.
A reproducer is available to the maintainers on request.

Changes in v2:
- also cover a coded size that is smaller than the visible size, and a
  change of the pixel format while CAPTURE is streaming
- drop the check of the stateless reference buffer: S_FMT is refused
  while buffers exist, so that buffer cannot be too small
- new subject and description
- Link to v1: https://patch.msgid.link/20261229-p-26-v1-1-1478f28569db@akamai.com
---
 drivers/media/test-drivers/vicodec/vicodec-core.c | 25 +++++++++++++++++++----
 1 file changed, 21 insertions(+), 4 deletions(-)

diff --git a/drivers/media/test-drivers/vicodec/vicodec-core.c b/drivers/media/test-drivers/vicodec/vicodec-core.c
index a6d12ab66a0f..33ceb6f6aaf3 100644
--- a/drivers/media/test-drivers/vicodec/vicodec-core.c
+++ b/drivers/media/test-drivers/vicodec/vicodec-core.c
@@ -252,6 +252,13 @@ static void update_state_from_header(struct vicodec_ctx *ctx)
 	ctx->state.quantization = ntohl(p_hdr->quantization);
 }
 
+/* Size of a decoded frame in the format that start_streaming() set up */
+static unsigned int vicodec_decoded_size(const struct v4l2_fwht_state *state)
+{
+	return state->coded_width * state->coded_height *
+	       state->info->sizeimage_mult / state->info->sizeimage_div;
+}
+
 static int device_process(struct vicodec_ctx *ctx,
 			  struct vb2_v4l2_buffer *src_vb,
 			  struct vb2_v4l2_buffer *dst_vb)
@@ -315,20 +322,29 @@ static int device_process(struct vicodec_ctx *ctx,
 			return comp_sz_or_errcode;
 		vb2_set_plane_payload(&dst_vb->vb2_buf, 0, comp_sz_or_errcode);
 	} else {
-		struct vicodec_q_data *q_dst;
 		unsigned int comp_frame_size = ntohl(ctx->state.header.size);
+		unsigned int size = vicodec_decoded_size(state);
 
-		q_dst = get_q_data(ctx, V4L2_BUF_TYPE_VIDEO_CAPTURE);
 		if (comp_frame_size > ctx->comp_max_size)
 			return -EINVAL;
-		state->info = q_dst->info;
+		/*
+		 * The decoder writes the visible size, using the format and
+		 * the coded size that start_streaming() stored in the state.
+		 * S_FMT can make the coded size smaller than the visible size,
+		 * and the CAPTURE buffers may have been allocated for a
+		 * smaller format before a stream header changed it.
+		 */
+		if (state->visible_width > state->coded_width ||
+		    state->visible_height > state->coded_height ||
+		    vb2_plane_size(&dst_vb->vb2_buf, 0) < size)
+			return -EINVAL;
 		ret = v4l2_fwht_decode(state, p_src, p_dst);
 		if (ret < 0)
 			return ret;
 		if (!ctx->is_stateless)
 			copy_cap_to_ref(p_dst, ctx->state.info, &ctx->state);
 
-		vb2_set_plane_payload(&dst_vb->vb2_buf, 0, q_dst->sizeimage);
+		vb2_set_plane_payload(&dst_vb->vb2_buf, 0, size);
 		if (ntohl(ctx->state.header.flags) & V4L2_FWHT_FL_I_FRAME)
 			dst_vb->flags |= V4L2_BUF_FLAG_KEYFRAME;
 		else
@@ -1592,6 +1608,7 @@ static int vicodec_start_streaming(struct vb2_queue *q,
 	total_planes_size = total_frame_size(q_data);
 	ctx->comp_max_size = total_planes_size;
 
+	state->info = info;
 	state->visible_width = q_data->visible_width;
 	state->visible_height = q_data->visible_height;
 	state->coded_width = q_data->coded_width;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-26-1bc4fde7015a

Best regards,
--  
Shahak Morag <smorag@akamai.com>

