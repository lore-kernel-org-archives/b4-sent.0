From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:25:50 -0600
Subject: [PATCH 3/3] media: venus: handle untagged EOS FBD and queue
 V4L2_EVENT_EOS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v1-3-9d1590128219@gmail.com>
References: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831547; l=4387;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=afsFlgU4tKBvRzv0W01sy3A3skQdt6BAo3l2AffQScQ=;
 b=jQkOFWzBmPxurO0qiiud9InnVvAQc7zWPZ0ol3S/mswf1cV8UHVRNVG5B++EFrNPYL/0wKTak
 SyZhcTCEphCBJd22x+CbYMjZpSb+drMURK2zDs2oTgH4qXwBGLnGrlF
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When draining on HFI 3xx, firmware can return an EOS FBD packet with
packet_buffer = 0 and output_tag = -1. venus_helper_find_buf() returns
NULL for this packet, leaving the drain hanging and never signaling
V4L2_EVENT_EOS to userspace.

Handle untagged V4L2_BUF_FLAG_LAST FBD packets in vdec_buf_done() and
venc_buf_done() by popping an available CAPTURE buffer (or setting
next_buf_last in vdec) and queueing V4L2_EVENT_EOS. Also ensure queued
CAPTURE buffers in VENUS_ENC_STATE_STOPPED carry V4L2_BUF_FLAG_LAST and
deliver next_buf_last in VENUS_DEC_STATE_STOPPED.

Tested on Motorola Moto X4 (sdm630-motorola-payton, Venus 4.4 /
VIDEO.VE.4.4-00060).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/vdec.c | 18 +++++++++++++++++-
 drivers/media/platform/qcom/venus/venc.c | 25 +++++++++++++++++++++----
 2 files changed, 38 insertions(+), 5 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/vdec.c b/drivers/media/platform/qcom/venus/vdec.c
index 6a43ea191da1..3be99c1d15ff 100644
--- a/drivers/media/platform/qcom/venus/vdec.c
+++ b/drivers/media/platform/qcom/venus/vdec.c
@@ -1382,7 +1382,8 @@ static void vdec_vb2_buf_queue(struct vb2_buffer *vb)
 	mutex_lock(&inst->lock);
 
 	if (inst->next_buf_last && V4L2_TYPE_IS_CAPTURE(vb->vb2_queue->type) &&
-	    inst->codec_state == VENUS_DEC_STATE_DRC) {
+	    (inst->codec_state == VENUS_DEC_STATE_DRC ||
+	     inst->codec_state == VENUS_DEC_STATE_STOPPED)) {
 		vbuf->flags |= V4L2_BUF_FLAG_LAST;
 		vbuf->sequence = inst->sequence_cap++;
 		vbuf->field = V4L2_FIELD_NONE;
@@ -1425,6 +1426,21 @@ static void vdec_buf_done(struct venus_inst *inst, unsigned int buf_type,
 		type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
 
 	vbuf = venus_helper_find_buf(inst, type, tag);
+	if (!vbuf && type == V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE &&
+	    (flags & V4L2_BUF_FLAG_LAST)) {
+		vbuf = v4l2_m2m_dst_buf_remove(inst->m2m_ctx);
+		if (!vbuf) {
+			const struct v4l2_event ev = { .type = V4L2_EVENT_EOS };
+
+			inst->next_buf_last = true;
+			if (inst->codec_state == VENUS_DEC_STATE_DRAIN) {
+				inst->drain_active = false;
+				inst->codec_state = VENUS_DEC_STATE_STOPPED;
+			}
+			v4l2_event_queue_fh(&inst->fh, &ev);
+			return;
+		}
+	}
 	if (!vbuf) {
 		venus_helper_change_dpb_owner(inst, vbuf, type, buf_type, tag);
 		return;
diff --git a/drivers/media/platform/qcom/venus/venc.c b/drivers/media/platform/qcom/venus/venc.c
index 0ee76204d57e..67ada787b0ee 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -1345,7 +1345,9 @@ static void venc_vb2_buf_queue(struct vb2_buffer *vb)
 
 	mutex_lock(&inst->lock);
 
-	if (inst->enc_state == VENUS_ENC_STATE_STOPPED) {
+	if (inst->enc_state == VENUS_ENC_STATE_STOPPED &&
+	    V4L2_TYPE_IS_CAPTURE(vb->vb2_queue->type)) {
+		vbuf->flags |= V4L2_BUF_FLAG_LAST;
 		vbuf->sequence = inst->sequence_cap++;
 		vbuf->field = V4L2_FIELD_NONE;
 		vb2_set_plane_payload(vb, 0, 0);
@@ -1384,6 +1386,18 @@ static void venc_buf_done(struct venus_inst *inst, unsigned int buf_type,
 		type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
 
 	vbuf = venus_helper_find_buf(inst, type, tag);
+	if (!vbuf && type == V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE &&
+	    (flags & V4L2_BUF_FLAG_LAST)) {
+		vbuf = v4l2_m2m_dst_buf_remove(inst->m2m_ctx);
+		if (!vbuf) {
+			const struct v4l2_event ev = { .type = V4L2_EVENT_EOS };
+
+			if (inst->enc_state == VENUS_ENC_STATE_DRAIN)
+				inst->enc_state = VENUS_ENC_STATE_STOPPED;
+			v4l2_event_queue_fh(&inst->fh, &ev);
+			return;
+		}
+	}
 	if (!vbuf)
 		return;
 
@@ -1395,9 +1409,12 @@ static void venc_buf_done(struct venus_inst *inst, unsigned int buf_type,
 		vb->planes[0].data_offset = data_offset;
 		vb->timestamp = timestamp_us * NSEC_PER_USEC;
 		vbuf->sequence = inst->sequence_cap++;
-		if ((vbuf->flags & V4L2_BUF_FLAG_LAST) &&
-		    inst->enc_state == VENUS_ENC_STATE_DRAIN) {
-			inst->enc_state = VENUS_ENC_STATE_STOPPED;
+		if (vbuf->flags & V4L2_BUF_FLAG_LAST) {
+			const struct v4l2_event ev = { .type = V4L2_EVENT_EOS };
+
+			if (inst->enc_state == VENUS_ENC_STATE_DRAIN)
+				inst->enc_state = VENUS_ENC_STATE_STOPPED;
+			v4l2_event_queue_fh(&inst->fh, &ev);
 		}
 	} else {
 		vbuf->sequence = inst->sequence_out++;

-- 
2.53.0

