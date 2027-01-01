From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 13:25:49 -0600
Subject: [PATCH 2/3] media: venus: venc: use static capture buffers and fix
 m2m double-submit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v1-2-9d1590128219@gmail.com>
References: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v1-0-9d1590128219@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798831547; l=4250;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=7Y2ua72oSgZg9cyAvO1QKAtZVAF/K/GVc/GKFOA1IPM=;
 b=ltRo3TIjg9xuHaor66BlUKQqcs9fKClf/KxkggueT8LRr/n+PneaMpxTf2GMRUwDCEOEFKx50
 oF4gf4R6RUHDlWSFC9dMUU1CcqmT+8hgTm1RTB19WFTSydoiqFM6f6V
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

HFI 1xx/3xx encoder firmware operates in static output buffer mode even
when SYS_INIT capabilities advertise dynamic mode, and rejects mid-stream
buffer allocation on CAPTURE. In addition, using
venus_helper_m2m_device_run() re-submits buffers already queued by
venus_helper_vb2_buf_queue(), triggering a firmware assertion in
VBUF_ReleaseByPtrEx (vbuffer.c:1219).

- Return false from is_dynamic_bufmode() for encoder sessions on
  IS_V1() || IS_V3().
- Reject VIDIOC_CREATE_BUFS on CAPTURE_MPLANE and enforce min = 8
  capture buffers on IS_V1() || IS_V3().
- Process initial queued capture and output buffers once in
  venc_start_streaming() and use a no-op venc_m2m_device_run(), matching
  vdec.c.

Tested on Motorola Moto X4 (sdm630-motorola-payton, Venus 4.4 /
VIDEO.VE.4.4-00060).

Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/helpers.c |  9 +++++++++
 drivers/media/platform/qcom/venus/venc.c    | 30 +++++++++++++++++++++++++++--
 2 files changed, 37 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/helpers.c b/drivers/media/platform/qcom/venus/helpers.c
index 59eee3dd9e06..e58ed2085b88 100644
--- a/drivers/media/platform/qcom/venus/helpers.c
+++ b/drivers/media/platform/qcom/venus/helpers.c
@@ -547,6 +547,15 @@ static bool is_dynamic_bufmode(struct venus_inst *inst)
 	if (IS_V4(core) || IS_V6(core))
 		return true;
 
+	/*
+	 * HFI 1xx/3xx encoder firmware does not implement
+	 * HFI_PROPERTY_PARAM_BUFFER_ALLOC_MODE and operates in static output
+	 * buffer mode even when SYS_INIT capabilities list dynamic mode.
+	 */
+	if (inst->session_type == VIDC_SESSION_TYPE_ENC &&
+	    (IS_V1(core) || IS_V3(core)))
+		return false;
+
 	caps = venus_caps_by_codec(core, inst->hfi_codec, inst->session_type);
 	if (!caps)
 		return false;
diff --git a/drivers/media/platform/qcom/venus/venc.c b/drivers/media/platform/qcom/venus/venc.c
index 79acf7c1ec9a..0ee76204d57e 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -569,6 +569,18 @@ venc_encoder_cmd(struct file *file, void *fh, struct v4l2_encoder_cmd *cmd)
 	return ret;
 }
 
+static int venc_create_bufs(struct file *file, void *fh,
+			    struct v4l2_create_buffers *b)
+{
+	struct venus_inst *inst = to_inst(file);
+
+	if (b->format.type == V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE &&
+	    (IS_V1(inst->core) || IS_V3(inst->core)))
+		return -ENOTTY;
+
+	return v4l2_m2m_ioctl_create_bufs(file, fh, b);
+}
+
 static const struct v4l2_ioctl_ops venc_ioctl_ops = {
 	.vidioc_querycap = venc_querycap,
 	.vidioc_enum_fmt_vid_cap = venc_enum_fmt,
@@ -583,7 +595,7 @@ static const struct v4l2_ioctl_ops venc_ioctl_ops = {
 	.vidioc_s_selection = venc_s_selection,
 	.vidioc_reqbufs = v4l2_m2m_ioctl_reqbufs,
 	.vidioc_querybuf = v4l2_m2m_ioctl_querybuf,
-	.vidioc_create_bufs = v4l2_m2m_ioctl_create_bufs,
+	.vidioc_create_bufs = venc_create_bufs,
 	.vidioc_prepare_buf = v4l2_m2m_ioctl_prepare_buf,
 	.vidioc_qbuf = v4l2_m2m_ioctl_qbuf,
 	.vidioc_expbuf = v4l2_m2m_ioctl_expbuf,
@@ -1150,6 +1162,8 @@ static int venc_queue_setup(struct vb2_queue *q,
 		inst->input_buf_size = sizes[0];
 		break;
 	case V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE:
+		if (IS_V1(core) || IS_V3(core))
+			min = 8;
 		*num_planes = inst->fmt_cap->num_planes;
 		*num_buffers = max(*num_buffers, min);
 		inst->num_output_bufs = *num_buffers;
@@ -1296,6 +1310,14 @@ static int venc_start_streaming(struct vb2_queue *q, unsigned int count)
 	if (ret)
 		goto error;
 
+	ret = venus_helper_process_initial_cap_bufs(inst);
+	if (ret)
+		goto error;
+
+	ret = venus_helper_process_initial_out_bufs(inst);
+	if (ret)
+		goto error;
+
 	inst->enc_state = VENUS_ENC_STATE_ENCODING;
 
 	mutex_unlock(&inst->lock);
@@ -1403,8 +1425,12 @@ static const struct hfi_inst_ops venc_hfi_ops = {
 	.event_notify = venc_event_notify,
 };
 
+static void venc_m2m_device_run(void *priv)
+{
+}
+
 static const struct v4l2_m2m_ops venc_m2m_ops = {
-	.device_run = venus_helper_m2m_device_run,
+	.device_run = venc_m2m_device_run,
 	.job_abort = venus_helper_m2m_job_abort,
 };
 

-- 
2.53.0

