From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 22:27:16 -0600
Subject: [PATCH v3 4/4] media: venus: venc: use static capture buffer mode
 on HFI 1xx/3xx
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v3-4-723af9df0770@gmail.com>
References: <20270101-venus-hfi3xx-v3-0-723af9df0770@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v3-0-723af9df0770@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Vishnu Reddy <busanna.reddy@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Stanimir Varbanov <stanimir.varbanov@linaro.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Tomasz Figa <tfiga@chromium.org>, 
 Alexandre Courbot <acourbot@chromium.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+samsung@kernel.org>, 
 Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864032; l=5525;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=Via4OiqmRJbFRzxyQLXTK5sqQqqgMliMqNMO6cBYOWI=;
 b=GARMXsrHKN8qq6HRSSTx4JRAKDeZkeY1Yqh4LDeYSkx+yCqpVIylE9Y/0OpaCFvEeVtJ8Zo0K
 H3JInErDiObBf6OB7Ja1K+fRJjBnVXhtwIB7pMTYHuUucberuBv6qEY
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

HFI 1xx/3xx encoder firmware does not implement
HFI_PROPERTY_PARAM_BUFFER_ALLOC_MODE and operates in static output
buffer mode even when SYS_INIT capabilities advertise dynamic mode.

Return false from is_dynamic_bufmode() for encoder sessions on
IS_V1() || IS_V3(), and match static firmware buffer-lifetime rules:
- Restrict dst_vq->io_modes to VB2_MMAP on IS_V1() || IS_V3() so
  userspace cannot swap DMABUF/USERPTR DMA backing mid-stream while
  firmware holds registered addresses.
- Disable VIDIOC_CREATE_BUFS via v4l2_disable_ioctl() in venc_probe()
  on IS_V1() || IS_V3() so both v4l2-compliance and userspace buffer
  pools (e.g. GStreamer v4l2bufferpool) correctly detect that dynamic
  buffer creation is unsupported without breaking count == 0 probes or
  hitting mid-stream -EBUSY failures.
- Query HFI_BUFFER_OUTPUT buffer requirements dynamically via
  venc_cap_num_buffers() using max(count_actual, count_min) to match
  venc_verify_conf(), instead of hardcoding a minimum buffer count.
- Keep runtime PM active across the buffer-requirement HFI queries in
  venc_queue_setup() and deinit (or abort) the HFI session on error if
  no buffers are allocated yet so a firmware session slot is not leaked.

Tested on Motorola Moto X4 (XT1900-1, SDM630 / Venus 4.4 /
VIDEO.VE.4.4-00060).

Fixes: f03835204f70 ("media: venus: helpers: rename a helper function and use buffer mode from caps")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/helpers.c |  9 ++++++
 drivers/media/platform/qcom/venus/venc.c    | 48 ++++++++++++++++++++++++-----
 2 files changed, 49 insertions(+), 8 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/helpers.c b/drivers/media/platform/qcom/venus/helpers.c
index 9245fdddda7a..3d5ee8673437 100644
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
index a80a89c86ba8..520c7aca48a4 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -1078,6 +1078,22 @@ static int venc_out_num_buffers(struct venus_inst *inst, unsigned int *num)
 	return 0;
 }
 
+static int venc_cap_num_buffers(struct venus_inst *inst, unsigned int *num)
+{
+	enum hfi_version ver = inst->core->res->hfi_version;
+	struct hfi_buffer_requirements bufreq;
+	int ret;
+
+	ret = venus_helper_get_bufreq(inst, HFI_BUFFER_OUTPUT, &bufreq);
+	if (ret)
+		return ret;
+
+	*num = max_t(u32, bufreq.count_actual,
+		     hfi_bufreq_get_count_min(&bufreq, ver));
+
+	return 0;
+}
+
 static int venc_queue_setup(struct vb2_queue *q,
 			    unsigned int *num_buffers, unsigned int *num_planes,
 			    unsigned int sizes[], struct device *alloc_devs[])
@@ -1128,10 +1144,6 @@ static int venc_queue_setup(struct vb2_queue *q,
 	if (ret)
 		goto put_power;
 
-	ret = venc_pm_put(inst, false);
-	if (ret)
-		return ret;
-
 	switch (q->type) {
 	case V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE:
 		*num_planes = inst->fmt_out->num_planes;
@@ -1150,6 +1162,12 @@ static int venc_queue_setup(struct vb2_queue *q,
 		inst->input_buf_size = sizes[0];
 		break;
 	case V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE:
+		if (IS_V1(core) || IS_V3(core)) {
+			ret = venc_cap_num_buffers(inst, &num);
+			if (ret)
+				break;
+			min = max(min, num);
+		}
 		*num_planes = inst->fmt_cap->num_planes;
 		*num_buffers = max(*num_buffers, min);
 		inst->num_output_bufs = *num_buffers;
@@ -1164,10 +1182,20 @@ static int venc_queue_setup(struct vb2_queue *q,
 		break;
 	}
 
-	return ret;
+	if (ret && !inst->buf_count) {
+		mutex_lock(&inst->lock);
+		if (hfi_session_deinit(inst) || inst->session_error)
+			hfi_session_abort(inst);
+		mutex_unlock(&inst->lock);
+	}
+
 put_power:
-	venc_pm_put(inst, false);
-	return ret;
+	if (ret) {
+		venc_pm_put(inst, false);
+		return ret;
+	}
+
+	return venc_pm_put(inst, false);
 }
 
 static int venc_buf_init(struct vb2_buffer *vb)
@@ -1454,7 +1482,8 @@ static int m2m_queue_init(void *priv, struct vb2_queue *src_vq,
 		return ret;
 
 	dst_vq->type = V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
-	dst_vq->io_modes = VB2_MMAP | VB2_USERPTR | VB2_DMABUF;
+	dst_vq->io_modes = (IS_V1(inst->core) || IS_V3(inst->core)) ?
+			   VB2_MMAP : (VB2_MMAP | VB2_USERPTR | VB2_DMABUF);
 	dst_vq->timestamp_flags = V4L2_BUF_FLAG_TIMESTAMP_COPY;
 	dst_vq->ops = &venc_vb2_ops;
 	dst_vq->mem_ops = &vb2_dma_contig_memops;
@@ -1607,6 +1636,9 @@ static int venc_probe(struct platform_device *pdev)
 	vdev->v4l2_dev = &core->v4l2_dev;
 	vdev->device_caps = V4L2_CAP_VIDEO_M2M_MPLANE | V4L2_CAP_STREAMING;
 
+	if (IS_V1(core) || IS_V3(core))
+		v4l2_disable_ioctl(vdev, VIDIOC_CREATE_BUFS);
+
 	ret = video_register_device(vdev, VFL_TYPE_VIDEO, -1);
 	if (ret)
 		goto err_vdev_release;

-- 
2.53.0

