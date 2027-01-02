From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 22:27:14 -0600
Subject: [PATCH v3 2/4] media: venus: venc: avoid double-submitting buffers
 in m2m device_run
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v3-2-723af9df0770@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864032; l=4277;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=mBX6BsdR+4gjZQNwend4A6g2yAExjy0idROcBsTni5U=;
 b=/xnuSK1AsCfhe4+Qwx2A/+7DpiYz+LGcq0AZXwHGzoFRVhgLh8Q/Ge+RKdk2BkUTGFI+sgPL/
 +twSd5MZv7+CT0ze9bz+Hvu3TrQxyK+zvdBLOpOuYcawqKtCFHYPaLG
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

venus_helper_m2m_device_run() re-submits buffers that were already
queued to firmware by venus_helper_vb2_buf_queue(), triggering a
firmware assertion in VBUF_ReleaseByPtrEx (vbuffer.c:1219) on Venus 4.4
(SDM630).

Switch venc_m2m_ops.device_run to a local no-op venc_m2m_device_run()
(matching vdec.c), submit initial queued capture and output buffers once
in venc_start_streaming(), and drop the now-unused
venus_helper_m2m_device_run() helper.

Set inst->enc_state = VENUS_ENC_STATE_ENCODING before submitting initial
buffers so venc_buf_done() cannot clobber a restarted session back to
VENUS_ENC_STATE_STOPPED. On initial submission failure, signal
venus_helper_vb2_queue_error() and return 0 so vb2_start_streaming()
does not see a non-empty done_list and stop_streaming() performs full
HFI and internal-buffer teardown.

Tested on Motorola Moto X4 (XT1900-1, SDM630 / Venus 4.4 /
VIDEO.VE.4.4-00060).

Fixes: aaaa93eda64b ("[media] media: venus: venc: add video encoder files")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/helpers.c | 25 -------------------------
 drivers/media/platform/qcom/venus/helpers.h |  1 -
 drivers/media/platform/qcom/venus/venc.c    | 20 +++++++++++++++++++-
 3 files changed, 19 insertions(+), 27 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/helpers.c b/drivers/media/platform/qcom/venus/helpers.c
index 59eee3dd9e06..29eae5673d91 100644
--- a/drivers/media/platform/qcom/venus/helpers.c
+++ b/drivers/media/platform/qcom/venus/helpers.c
@@ -1668,31 +1668,6 @@ int venus_helper_vb2_start_streaming(struct venus_inst *inst)
 }
 EXPORT_SYMBOL_GPL(venus_helper_vb2_start_streaming);
 
-void venus_helper_m2m_device_run(void *priv)
-{
-	struct venus_inst *inst = priv;
-	struct v4l2_m2m_ctx *m2m_ctx = inst->m2m_ctx;
-	struct v4l2_m2m_buffer *buf, *n;
-	int ret;
-
-	mutex_lock(&inst->lock);
-
-	v4l2_m2m_for_each_dst_buf_safe(m2m_ctx, buf, n) {
-		ret = session_process_buf(inst, &buf->vb);
-		if (ret)
-			return_buf_error(inst, &buf->vb);
-	}
-
-	v4l2_m2m_for_each_src_buf_safe(m2m_ctx, buf, n) {
-		ret = session_process_buf(inst, &buf->vb);
-		if (ret)
-			return_buf_error(inst, &buf->vb);
-	}
-
-	mutex_unlock(&inst->lock);
-}
-EXPORT_SYMBOL_GPL(venus_helper_m2m_device_run);
-
 void venus_helper_m2m_job_abort(void *priv)
 {
 	struct venus_inst *inst = priv;
diff --git a/drivers/media/platform/qcom/venus/helpers.h b/drivers/media/platform/qcom/venus/helpers.h
index 358e4f39c9c0..a3fb23b0b1b4 100644
--- a/drivers/media/platform/qcom/venus/helpers.h
+++ b/drivers/media/platform/qcom/venus/helpers.h
@@ -25,7 +25,6 @@ void venus_helper_vb2_buf_queue(struct vb2_buffer *vb);
 void venus_helper_vb2_stop_streaming(struct vb2_queue *q);
 int venus_helper_vb2_start_streaming(struct venus_inst *inst);
 void venus_helper_vb2_queue_error(struct venus_inst *inst);
-void venus_helper_m2m_device_run(void *priv);
 void venus_helper_m2m_job_abort(void *priv);
 int venus_helper_get_bufreq(struct venus_inst *inst, u32 type,
 			    struct hfi_buffer_requirements *req);
diff --git a/drivers/media/platform/qcom/venus/venc.c b/drivers/media/platform/qcom/venus/venc.c
index 79acf7c1ec9a..01e3e5ecee9d 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -1298,6 +1298,20 @@ static int venc_start_streaming(struct vb2_queue *q, unsigned int count)
 
 	inst->enc_state = VENUS_ENC_STATE_ENCODING;
 
+	ret = venus_helper_process_initial_cap_bufs(inst);
+	if (ret) {
+		venus_helper_vb2_queue_error(inst);
+		mutex_unlock(&inst->lock);
+		return 0;
+	}
+
+	ret = venus_helper_process_initial_out_bufs(inst);
+	if (ret) {
+		venus_helper_vb2_queue_error(inst);
+		mutex_unlock(&inst->lock);
+		return 0;
+	}
+
 	mutex_unlock(&inst->lock);
 
 	return 0;
@@ -1403,8 +1417,12 @@ static const struct hfi_inst_ops venc_hfi_ops = {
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

