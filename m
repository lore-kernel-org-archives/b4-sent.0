From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Thu, 24 Dec 2026 11:52:11 +0100
Subject: [PATCH v2 2/4] media: iris: requeue the DPBs when
 V4L2_DEC_CMD_START ends a drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-iris-gen1-seq-unchanged-v2-2-82cafe095ddd@rapaille.org>
References: <20261224-iris-gen1-seq-unchanged-v2-0-82cafe095ddd@rapaille.org>
In-Reply-To: <20261224-iris-gen1-seq-unchanged-v2-0-82cafe095ddd@rapaille.org>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Stefan Schmidt <stefan.schmidt@linaro.org>
Cc: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, Alexandre Rapaille <alexandre@rapaille.org>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798109530; l=3697;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=lk6tPzuF+IXpMbEWBFz8CJppHOJ111l9qRIRScxW4+8=;
 b=q/466COUC1O9G8BPEoNaVHPmbcZDTGlZizHPhvSTqqo2lZVcfra89iLyz9NLJgbuShohXeMB5
 Fl6yxxkYGWtAYNxDaNaTQxbTVwW7rtTfoc1Rif5oWU5ZvmuW0s0OI1R
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

At the end of a drain the driver flushes the Gen1 firmware, which hands
back all its picture buffers, the DPBs included. When the client resumes
with V4L2_DEC_CMD_START, the capture buffers and the new input are queued
again, but the DPBs are not. The firmware has nothing to decode into, and
the client waits forever for the next frame.

Wait for the flush to finish, then queue the DPBs before resuming. Take
the queue lock as well: STREAMOFF waits for a flush too, and only one
waiter is woken up.

Don't record the frame size on a returned DPB: it would be sent back to
the firmware when the DPB is queued again.

Fixes: d09100763bed ("media: iris: add support for drain sequence")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
 drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c |  5 +++++
 drivers/media/platform/qcom/iris/iris_vdec.c              | 13 +++++++++++++
 drivers/media/platform/qcom/iris/iris_vidc.c              |  3 +++
 3 files changed, 21 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
index ffa98139f0eb..b41f60dcc0b5 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
@@ -472,6 +472,11 @@ static void iris_hfi_gen1_session_ftb_done(struct iris_inst *inst, void *packet)
 	if (!found)
 		goto error;
 
+	if (buf->type == BUF_DPB) {
+		buf->attr &= ~BUF_ATTR_QUEUED;
+		return;
+	}
+
 	buf->data_offset = offset;
 	buf->data_size = filled_len;
 
diff --git a/drivers/media/platform/qcom/iris/iris_vdec.c b/drivers/media/platform/qcom/iris/iris_vdec.c
index cd8ed15dc3ca..ae7b32dbb3fa 100644
--- a/drivers/media/platform/qcom/iris/iris_vdec.c
+++ b/drivers/media/platform/qcom/iris/iris_vdec.c
@@ -483,6 +483,15 @@ int iris_vdec_start_cmd(struct iris_inst *inst)
 
 	dst_vq = v4l2_m2m_get_dst_vq(inst->m2m_ctx);
 
+	/* the DPBs come back with the flush at the end of a Gen1 drain */
+	if (iris_drain_pending(inst) && inst->flush_responses_pending) {
+		ret = iris_wait_for_session_response(inst, true);
+		if (ret)
+			return ret;
+		if (inst->state == IRIS_INST_ERROR)
+			return -EBUSY;
+	}
+
 	if (inst->sub_state & IRIS_INST_SUB_DRC &&
 	    inst->sub_state & IRIS_INST_SUB_DRC_LAST) {
 		vb2_clear_last_buffer_dequeued(dst_vq);
@@ -504,6 +513,10 @@ int iris_vdec_start_cmd(struct iris_inst *inst)
 		}
 	} else if (inst->sub_state & IRIS_INST_SUB_DRAIN &&
 		   inst->sub_state & IRIS_INST_SUB_DRAIN_LAST) {
+		ret = iris_queue_internal_buffers(inst, V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE);
+		if (ret)
+			return ret;
+
 		vb2_clear_last_buffer_dequeued(dst_vq);
 		clear_sub_state = IRIS_INST_SUB_DRAIN | IRIS_INST_SUB_DRAIN_LAST;
 		if (inst->sub_state & IRIS_INST_SUB_INPUT_PAUSE) {
diff --git a/drivers/media/platform/qcom/iris/iris_vidc.c b/drivers/media/platform/qcom/iris/iris_vidc.c
index 0101983c4505..6a3f53ef703a 100644
--- a/drivers/media/platform/qcom/iris/iris_vidc.c
+++ b/drivers/media/platform/qcom/iris/iris_vidc.c
@@ -591,6 +591,8 @@ static int iris_dec_cmd(struct file *filp, void *fh,
 	struct iris_inst *inst = iris_get_inst(filp);
 	int ret = 0;
 
+	/* serialise with STREAMOFF, both may wait for a flush */
+	mutex_lock(&inst->ctx_q_lock);
 	mutex_lock(&inst->lock);
 
 	if (dec->cmd != V4L2_DEC_CMD_STOP && dec->cmd != V4L2_DEC_CMD_START) {
@@ -615,6 +617,7 @@ static int iris_dec_cmd(struct file *filp, void *fh,
 
 unlock:
 	mutex_unlock(&inst->lock);
+	mutex_unlock(&inst->ctx_q_lock);
 
 	return ret;
 }

-- 
2.43.0

