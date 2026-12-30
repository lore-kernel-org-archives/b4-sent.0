From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 30 Dec 2026 12:24:24 +0100
Subject: [PATCH v3 3/5] media: iris: hold back input queued during a Gen1
 decoder drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-3-789b0ff1effa@rapaille.org>
References: <20261230-iris-gen1-seq-unchanged-v3-0-789b0ff1effa@rapaille.org>
In-Reply-To: <20261230-iris-gen1-seq-unchanged-v3-0-789b0ff1effa@rapaille.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=8044;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=m8fwSWjGWEMEAX3I+Df0asUivVQT8W1N9ywYQkyw7M8=;
 b=IPlMAlkDO1pSl9j3N7y4FWCtJrBXn7eNZeHNhbh3PvON+5g6G4vSrkaKP020Y+Ec6UOr1Q2Gh
 Wfmm23n/0TDDmHghHzNYwUm38OCkl4HJFEea+Y3DYWKtiPW+K2BgB/u
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A client playing streams back to back may queue the next one after
V4L2_DEC_CMD_STOP, before it resumes. The decoder has to accept it, but
must not process it yet. The driver passes it on at once, and the Gen1
firmware starts decoding it.

If the next stream has another size, the firmware reports the change
while the client is still ending the drain, and decoding can't resume. If
the client resumes by restarting the capture queue, the frames already
decoded from the new stream are lost.

Hold the new input in the driver until the client resumes after the LAST
buffer, with V4L2_DEC_CMD_START or by restarting the capture queue.

If the session fails meanwhile, the held input never comes back, so
report the error on the queues to wake up waiting clients.

Send the held input before the capture buffers when the capture queue
restarts. If sending it fails, STREAMON fails and the client may free the
capture buffers, so the firmware must not have them yet.

Take the queue lock in decoder commands: STREAMOFF drops the instance
lock while it waits for a flush, and a STOP in between would hold back
the input of the next stream.

Resuming by restarting the OUTPUT queue still fails, as before, and so
does restarting the capture queue for VP9. This series doesn't fix that.

Fixes: d09100763bed ("media: iris: add support for drain sequence")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
 drivers/media/platform/qcom/iris/iris_instance.h |  2 ++
 drivers/media/platform/qcom/iris/iris_state.c    |  4 ++++
 drivers/media/platform/qcom/iris/iris_vb2.c      |  8 ++++++-
 drivers/media/platform/qcom/iris/iris_vdec.c     | 29 ++++++++++++++++++++++--
 drivers/media/platform/qcom/iris/iris_vdec.h     |  1 +
 drivers/media/platform/qcom/iris/iris_vidc.c     |  3 +++
 6 files changed, 44 insertions(+), 3 deletions(-)

diff --git a/drivers/media/platform/qcom/iris/iris_instance.h b/drivers/media/platform/qcom/iris/iris_instance.h
index 771269e705d9..dca4f06b1c1e 100644
--- a/drivers/media/platform/qcom/iris/iris_instance.h
+++ b/drivers/media/platform/qcom/iris/iris_instance.h
@@ -56,6 +56,7 @@ struct iris_hfi_session_ops;
  * @metadata_idx: index for metadata buffer
  * @codec: codec type
  * @last_buffer_dequeued: a flag to indicate that last buffer is sent by driver
+ * @hold_input: hold back new input after a Gen1 drain, until resume or OUTPUT streamoff
  * @last_buf_ns: start time of received input buffer for current one second FPS window
  * @frame_counter: input buffer counter for current one second FPS window
  * @frame_rate: frame rate of current instance
@@ -104,6 +105,7 @@ struct iris_inst {
 	u32				metadata_idx;
 	u32				codec;
 	bool				last_buffer_dequeued;
+	bool				hold_input;
 	u64				last_buf_ns;
 	u32				frame_counter;
 	u32				frame_rate;
diff --git a/drivers/media/platform/qcom/iris/iris_state.c b/drivers/media/platform/qcom/iris/iris_state.c
index 5552725c614e..dbf17faff29d 100644
--- a/drivers/media/platform/qcom/iris/iris_state.c
+++ b/drivers/media/platform/qcom/iris/iris_state.c
@@ -64,6 +64,10 @@ int iris_inst_change_state(struct iris_inst *inst,
 		inst->state, request_state);
 	inst->state = request_state;
 
+	/* clients may wait for held input, which never comes back after an error */
+	if (request_state == IRIS_INST_ERROR && inst->hold_input)
+		iris_vb2_queue_error(inst);
+
 	return 0;
 }
 
diff --git a/drivers/media/platform/qcom/iris/iris_vb2.c b/drivers/media/platform/qcom/iris/iris_vb2.c
index 8faf709c26c1..4f24479c0773 100644
--- a/drivers/media/platform/qcom/iris/iris_vb2.c
+++ b/drivers/media/platform/qcom/iris/iris_vb2.c
@@ -201,7 +201,10 @@ int iris_vb2_start_streaming(struct vb2_queue *q, unsigned int count)
 			ret = iris_queue_deferred_buffers(inst, BUF_INPUT);
 
 		if (!ret && inst->state == IRIS_INST_STREAMING) {
-			ret = iris_queue_internal_deferred_buffers(inst, BUF_DPB);
+			/* first: if it fails, the firmware must not own capture buffers */
+			ret = iris_vdec_release_input(inst);
+			if (!ret)
+				ret = iris_queue_internal_deferred_buffers(inst, BUF_DPB);
 			if (!ret)
 				ret = iris_queue_deferred_buffers(inst, BUF_OUTPUT);
 		}
@@ -244,6 +247,9 @@ void iris_vb2_stop_streaming(struct vb2_queue *q)
 	    !V4L2_TYPE_IS_CAPTURE(q->type))
 		goto exit;
 
+	if (V4L2_TYPE_IS_OUTPUT(q->type))
+		inst->hold_input = false;
+
 	ret = iris_session_streamoff(inst, q->type);
 	if (ret)
 		goto exit;
diff --git a/drivers/media/platform/qcom/iris/iris_vdec.c b/drivers/media/platform/qcom/iris/iris_vdec.c
index cd8ed15dc3ca..89bffd63bc7d 100644
--- a/drivers/media/platform/qcom/iris/iris_vdec.c
+++ b/drivers/media/platform/qcom/iris/iris_vdec.c
@@ -448,7 +448,7 @@ int iris_vdec_qbuf(struct iris_inst *inst, struct vb2_v4l2_buffer *vbuf)
 		iris_set_ts_metadata(inst, vbuf);
 
 	q = v4l2_m2m_get_vq(inst->m2m_ctx, vb2->type);
-	if (!vb2_is_streaming(q)) {
+	if (!vb2_is_streaming(q) || (buf->type == BUF_INPUT && inst->hold_input)) {
 		buf->attr |= BUF_ATTR_DEFERRED;
 		return 0;
 	}
@@ -474,6 +474,24 @@ int iris_vdec_qbuf(struct iris_inst *inst, struct vb2_v4l2_buffer *vbuf)
 	return iris_queue_buffer(inst, buf);
 }
 
+/* queue the input held back since V4L2_DEC_CMD_STOP, once the drain is over */
+int iris_vdec_release_input(struct iris_inst *inst)
+{
+	int ret;
+
+	if (!inst->hold_input || inst->sub_state & IRIS_INST_SUB_DRAIN)
+		return 0;
+
+	/* newer input must not overtake input that failed to go out */
+	ret = iris_queue_deferred_buffers(inst, BUF_INPUT);
+	if (ret)
+		iris_inst_change_state(inst, IRIS_INST_ERROR);
+
+	inst->hold_input = false;
+
+	return ret;
+}
+
 int iris_vdec_start_cmd(struct iris_inst *inst)
 {
 	const struct iris_hfi_session_ops *hfi_ops = inst->hfi_session_ops;
@@ -536,7 +554,11 @@ int iris_vdec_start_cmd(struct iris_inst *inst)
 
 	inst->last_buffer_dequeued = false;
 
-	return iris_inst_change_sub_state(inst, clear_sub_state, 0);
+	ret = iris_inst_change_sub_state(inst, clear_sub_state, 0);
+	if (ret)
+		return ret;
+
+	return iris_vdec_release_input(inst);
 }
 
 int iris_vdec_stop_cmd(struct iris_inst *inst)
@@ -548,5 +570,8 @@ int iris_vdec_stop_cmd(struct iris_inst *inst)
 	if (ret)
 		return ret;
 
+	/* Gen1 firmware doesn't pause after a drain, it would decode new input right away */
+	inst->hold_input = !hfi_ops->session_resume_drain;
+
 	return iris_inst_change_sub_state(inst, 0, IRIS_INST_SUB_DRAIN);
 }
diff --git a/drivers/media/platform/qcom/iris/iris_vdec.h b/drivers/media/platform/qcom/iris/iris_vdec.h
index 5123d2a340e1..8451911b3b7e 100644
--- a/drivers/media/platform/qcom/iris/iris_vdec.h
+++ b/drivers/media/platform/qcom/iris/iris_vdec.h
@@ -18,6 +18,7 @@ void iris_vdec_src_change(struct iris_inst *inst);
 int iris_vdec_streamon_input(struct iris_inst *inst);
 int iris_vdec_streamon_output(struct iris_inst *inst);
 int iris_vdec_qbuf(struct iris_inst *inst, struct vb2_v4l2_buffer *vbuf);
+int iris_vdec_release_input(struct iris_inst *inst);
 int iris_vdec_start_cmd(struct iris_inst *inst);
 int iris_vdec_stop_cmd(struct iris_inst *inst);
 
diff --git a/drivers/media/platform/qcom/iris/iris_vidc.c b/drivers/media/platform/qcom/iris/iris_vidc.c
index 0101983c4505..842e7f139ead 100644
--- a/drivers/media/platform/qcom/iris/iris_vidc.c
+++ b/drivers/media/platform/qcom/iris/iris_vidc.c
@@ -591,6 +591,8 @@ static int iris_dec_cmd(struct file *filp, void *fh,
 	struct iris_inst *inst = iris_get_inst(filp);
 	int ret = 0;
 
+	/* serialise with STREAMOFF, it drops inst->lock to wait for a flush */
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

