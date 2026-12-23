From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 23 Dec 2026 10:17:56 +0100
Subject: [PATCH] media: iris: don't restart Gen1 decoding when the sequence
 is unchanged
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-iris-gen1-seq-unchanged-v1-1-3daa31ff751e@rapaille.org>
X-B4-Tracking: v=1; b=H4sIAMORK2sC/yWNwQ6CMBBEf4Xs2U3sIpj4K8ZDW1ZcD4t0qTEh/
 LstHN9k5s0KxknY4NaskPgrJpMWcKcG4svryChDYaAz9Y6oRUliOLI6NJ4x69Ea0HO8dhQvXds
 TlPUn8VN+u/n+ONhyeHNcqq42gjfGkHxR1CjrNOOelR8H2/YH2KFg6ZwAAAA=
X-Change-ID: 20261223-iris-gen1-seq-unchanged-aec752c45362
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Stefan Schmidt <stefan.schmidt@linaro.org>
Cc: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, stable@vger.kernel.org, 
 Alexandre Rapaille <alexandre@rapaille.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798017476; l=4754;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=VwfSXW8xqB6j3VZnRYq36EjK/MCr2tjh6An/72oFZOM=;
 b=sG0ofT1plm9/ty5kbtaqgo8C28YrKCHVlJmxNePahzs725pypuXulvGMwmD3kVdSgs5GXHVki
 YuAlB0zYY/lB0ZNy0djD5OeuyfKQWMXW0EzqeKlcZoXhJWqsHSLrVme
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the firmware reports a new sequence, the driver always restarts
capture, even when nothing has changed. On Agatti with Gen1 firmware,
for VP9 at some sizes, this makes the firmware report it again on the
next frame. A 1280x720 video decodes 3 frames, then the firmware
crashes.

Compare the new size, colors, etc. with the current setup. If nothing
changed and the buffers are sufficient, just tell the firmware to
continue, as Qualcomm's downstream driver does.

Fixes: 84e17adae3e3 ("media: iris: add support for dynamic resolution change")
Fixes: e53f8feb2e40 ("media: iris: implement support for the Agatti platform")
Cc: stable@vger.kernel.org # 7.4
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
Tested on the Arduino UNO Q with VP9, H.264 and HEVC, comparing every
frame with a software decode. I have no other Gen1 platform to test on.

Based on next-20261221. Also tested on top of Dmitry's decoder fixes v2,
which needs a small context fixup. That series stops the crash, but
1280x720 VP9 still restarts on every frame without this patch:
https://lore.kernel.org/r/20261218-iris-gen1-fixes-v2-0-5eaaf1d8b652@oss.qualcomm.com

Neil's patch does something similar for Gen2, after a seek only:
https://lore.kernel.org/r/20261125-topic-iris-decoder-drc-fixes-v1-9-58b9f6b3fe86@linaro.org
---
 .../platform/qcom/iris/iris_hfi_gen1_response.c    | 45 ++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
index ffa98139f0eb..91c676df01ce 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
@@ -172,9 +172,38 @@ static void iris_hfi_gen1_read_changed_params(struct iris_inst *inst,
 	}
 }
 
+static bool iris_hfi_gen1_seq_unchanged(struct iris_inst *inst,
+					const struct v4l2_pix_format_mplane *old_ip,
+					const struct v4l2_pix_format_mplane *old_op,
+					const struct iris_hfi_rect_desc *old_crop,
+					u32 old_fw_min_count)
+{
+	const struct v4l2_pix_format_mplane *ip = &inst->fmt_src->fmt.pix_mp;
+	const struct v4l2_pix_format_mplane *op = &inst->fmt_dst->fmt.pix_mp;
+	struct vb2_queue *dst_q = v4l2_m2m_get_dst_vq(inst->m2m_ctx);
+
+	return ip->width == old_ip->width && ip->height == old_ip->height &&
+		op->width == old_op->width && op->height == old_op->height &&
+		op->plane_fmt[0].bytesperline == old_op->plane_fmt[0].bytesperline &&
+		op->plane_fmt[0].sizeimage == old_op->plane_fmt[0].sizeimage &&
+		op->colorspace == old_op->colorspace &&
+		op->xfer_func == old_op->xfer_func &&
+		op->ycbcr_enc == old_op->ycbcr_enc &&
+		op->quantization == old_op->quantization &&
+		inst->crop.left == old_crop->left && inst->crop.top == old_crop->top &&
+		inst->crop.width == old_crop->width && inst->crop.height == old_crop->height &&
+		inst->fw_min_count == old_fw_min_count &&
+		vb2_get_num_buffers(dst_q) >= inst->buffers[BUF_OUTPUT].min_count;
+}
+
 static void iris_hfi_gen1_event_seq_changed(struct iris_inst *inst,
 					    struct hfi_msg_event_notify_pkt *pkt)
 {
+	struct v4l2_pix_format_mplane old_ip = inst->fmt_src->fmt.pix_mp;
+	struct v4l2_pix_format_mplane old_op = inst->fmt_dst->fmt.pix_mp;
+	struct iris_hfi_rect_desc old_crop = inst->crop;
+	u32 old_fw_min_count = inst->fw_min_count;
+	enum iris_inst_sub_state old_sub_state = inst->sub_state;
 	struct hfi_session_flush_pkt flush_pkt;
 	u32 num_properties_changed;
 	int ret;
@@ -200,6 +229,22 @@ static void iris_hfi_gen1_event_seq_changed(struct iris_inst *inst,
 
 	iris_hfi_gen1_read_changed_params(inst, pkt);
 
+	/* On Agatti, restarting capture here makes the next VP9 frame raise this event again */
+	if (pkt->event_data1 == HFI_EVENT_DATA_SEQUENCE_CHANGED_SUFFICIENT_BUF_RESOURCES &&
+	    inst->state == IRIS_INST_STREAMING &&
+	    iris_hfi_gen1_seq_unchanged(inst, &old_ip, &old_op, &old_crop,
+					old_fw_min_count)) {
+		ret = inst->hfi_session_ops->session_resume_drc(inst,
+								V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE);
+		if (ret) {
+			iris_vb2_queue_error(inst);
+			iris_inst_change_state(inst, IRIS_INST_ERROR);
+			return;
+		}
+		iris_inst_change_sub_state(inst, inst->sub_state & ~old_sub_state, 0);
+		return;
+	}
+
 	if (inst->state != IRIS_INST_ERROR && !(inst->sub_state & IRIS_INST_SUB_FIRST_IPSC)) {
 
 		flush_pkt.shdr.hdr.size = sizeof(struct hfi_session_flush_pkt);

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261223-iris-gen1-seq-unchanged-aec752c45362

Best regards,
--  
Alexandre Rapaille <alexandre@rapaille.org>

