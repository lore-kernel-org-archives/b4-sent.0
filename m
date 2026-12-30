From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 30 Dec 2026 12:24:26 +0100
Subject: [PATCH v3 5/5] media: iris: don't restart Gen1 decoding when the
 sequence is unchanged
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-5-789b0ff1effa@rapaille.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=3661;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=MLFYb5HidwQvexBhz4mxX8ZPTXKkrJU2W72vbtHHyXs=;
 b=Rk7WeV8TyAxz2uvUG9EisnSZLFBfQ2RFwSxSHzkihYAAxj+K19FpOfjb/4gGS/gWVFYSKh5pA
 kPAGsqGcLdcBQBMXt+pFoWdaE1VXl3oi5HXmO/JeB1vG/gMstwRRt3b
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware reports a new sequence while decoding, the driver
flushes and makes the client restart capture, even when nothing has
changed. On Agatti with Gen1 firmware, for VP9 at some sizes, restarting
capture makes the firmware report a new sequence again on the next
frame. A 1280x720 video decodes 3 frames, then the firmware crashes.

Compare the new size, crop, colors and buffer count with the current
setup. If nothing really changed and the buffers are sufficient, just
send CONTINUE without a flush, similar to Qualcomm's downstream driver.

The restart is as old as the driver, but the crash was only seen on
Agatti, so this fixes the commit that added Agatti. The change applies to
all Gen1 platforms, but was only tested on Agatti.

Fixes: e53f8feb2e40 ("media: iris: implement support for the Agatti platform")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
 .../platform/qcom/iris/iris_hfi_gen1_response.c    | 49 ++++++++++++++++++++++
 1 file changed, 49 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
index ef753f9dbab1..1eddc62332d1 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
@@ -172,9 +172,46 @@ static void iris_hfi_gen1_read_changed_params(struct iris_inst *inst,
 	}
 }
 
+static bool iris_hfi_gen1_seq_unchanged(struct iris_inst *inst,
+					const struct v4l2_pix_format_mplane *old_ip,
+					const struct v4l2_pix_format_mplane *old_op,
+					const struct iris_hfi_rect_desc *old_crop,
+					u32 old_fw_min_count)
+{
+	if (memcmp(&inst->fmt_src->fmt.pix_mp, old_ip, sizeof(*old_ip)))
+		return false;
+
+	if (memcmp(&inst->fmt_dst->fmt.pix_mp, old_op, sizeof(*old_op)))
+		return false;
+
+	if (memcmp(&inst->crop, old_crop, sizeof(*old_crop)))
+		return false;
+
+	return inst->fw_min_count == old_fw_min_count;
+}
+
+static void iris_hfi_gen1_skip_drc(struct iris_inst *inst)
+{
+	int ret;
+
+	ret = inst->hfi_session_ops->session_resume_drc(inst, V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE);
+	if (ret) {
+		iris_vb2_queue_error(inst);
+		iris_inst_change_state(inst, IRIS_INST_ERROR);
+		return;
+	}
+
+	/* undo iris_inst_sub_state_change_drc() */
+	iris_inst_change_sub_state(inst, IRIS_INST_SUB_DRC | IRIS_INST_SUB_INPUT_PAUSE, 0);
+}
+
 static void iris_hfi_gen1_event_seq_changed(struct iris_inst *inst,
 					    struct hfi_msg_event_notify_pkt *pkt)
 {
+	struct v4l2_pix_format_mplane old_ip = inst->fmt_src->fmt.pix_mp;
+	struct v4l2_pix_format_mplane old_op = inst->fmt_dst->fmt.pix_mp;
+	struct iris_hfi_rect_desc old_crop = inst->crop;
+	u32 old_fw_min_count = inst->fw_min_count;
 	struct hfi_session_flush_pkt flush_pkt;
 	u32 num_properties_changed;
 	int ret;
@@ -200,6 +237,18 @@ static void iris_hfi_gen1_event_seq_changed(struct iris_inst *inst,
 
 	iris_hfi_gen1_read_changed_params(inst, pkt);
 
+	/*
+	 * Nothing changed, just continue. On Agatti, a capture restart makes the
+	 * firmware send this event again for VP9 at some sizes.
+	 */
+	if (pkt->event_data1 == HFI_EVENT_DATA_SEQUENCE_CHANGED_SUFFICIENT_BUF_RESOURCES &&
+	    inst->state == IRIS_INST_STREAMING &&
+	    iris_hfi_gen1_seq_unchanged(inst, &old_ip, &old_op, &old_crop,
+					old_fw_min_count)) {
+		iris_hfi_gen1_skip_drc(inst);
+		return;
+	}
+
 	if (inst->state != IRIS_INST_ERROR && !(inst->sub_state & IRIS_INST_SUB_FIRST_IPSC)) {
 
 		flush_pkt.shdr.hdr.size = sizeof(struct hfi_session_flush_pkt);

-- 
2.43.0

