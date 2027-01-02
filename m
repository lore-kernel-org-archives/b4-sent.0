From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 23:06:36 -0600
Subject: [PATCH v4 3/4] media: venus: keep registeredbufs and re-init
 encoder session on STREAMON
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v4-3-b5321827f598@gmail.com>
References: <20270101-venus-hfi3xx-v4-0-b5321827f598@gmail.com>
In-Reply-To: <20270101-venus-hfi3xx-v4-0-b5321827f598@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798866394; l=4075;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=Gkj9y5DxlSIz9omfJ9sY7dKg6I+p4l90wmOI2mC7+fY=;
 b=e6MJsRnnx4znZA1klqXkxWbPfYTMJ1IbnyuB0RJIqLisi0+OT3k5Bf5kGhJPrBgPwxBH5B6hE
 zkIxOq2e+8CBbgl+HtlzrlxRTVogHfozN6jXsWrMZEK82MgOQwUTmRC
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

venus_helper_vb2_buf_init() adds capture buffers to inst->registeredbufs
only once when vb2 allocates them. Because venus_helper_unregister_bufs()
detaches each entry with list_del_init() and
venus_helper_vb2_stop_streaming() resets inst->registeredbufs, a
VIDIOC_STREAMON retry after hfi_session_load_res() failure or a
STREAMOFF/STREAMON restart without re-running REQBUFS registers zero
capture buffers in static buffer mode and submits unregistered buffers
to firmware.

In addition, venus_helper_vb2_stop_streaming() calls
hfi_session_deinit(), leaving inst->state in INST_UNINIT, while
venc_start_streaming() relies on venc_queue_setup() having initialized
the session. A subsequent STREAMON without REQBUFS fails in
venc_set_properties() with -EINVAL.

Leave entries on inst->registeredbufs in venus_helper_unregister_bufs(),
remove the list reset in venus_helper_vb2_stop_streaming(), call
venc_init_session() in venc_start_streaming() before
venus_pm_acquire_core() while runtime PM and inst->lock are held (a
no-op via -EALREADY when already initialized), and release the acquired
core on subsequent venc_start_streaming() errors.

Fixes: af2c3834c8ca ("[media] media: venus: adding core part and helper functions")
Fixes: bbd770aee018 ("media: venus: init registered list on streamoff")
Fixes: 5f2ca73dcca9 ("media: venus: venc: Init the session only once in queue_setup")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/helpers.c |  6 ++----
 drivers/media/platform/qcom/venus/venc.c    | 17 ++++++++++++-----
 2 files changed, 14 insertions(+), 9 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/helpers.c b/drivers/media/platform/qcom/venus/helpers.c
index 29eae5673d91..9245fdddda7a 100644
--- a/drivers/media/platform/qcom/venus/helpers.c
+++ b/drivers/media/platform/qcom/venus/helpers.c
@@ -556,17 +556,16 @@ static bool is_dynamic_bufmode(struct venus_inst *inst)
 
 int venus_helper_unregister_bufs(struct venus_inst *inst)
 {
-	struct venus_buffer *buf, *n;
 	struct hfi_buffer_desc bd;
+	struct venus_buffer *buf;
 	int ret = 0;
 
 	if (is_dynamic_bufmode(inst))
 		return 0;
 
-	list_for_each_entry_safe(buf, n, &inst->registeredbufs, reg_list) {
+	list_for_each_entry(buf, &inst->registeredbufs, reg_list) {
 		fill_buffer_desc(buf, &bd, true);
 		ret = hfi_session_unset_buffers(inst, &bd);
-		list_del_init(&buf->reg_list);
 	}
 
 	return ret;
@@ -1565,7 +1564,6 @@ void venus_helper_vb2_stop_streaming(struct vb2_queue *q)
 		venus_helper_free_dpb_bufs(inst);
 
 		venus_pm_load_scale(inst);
-		INIT_LIST_HEAD(&inst->registeredbufs);
 	}
 
 	venus_helper_buffers_done(inst, V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE,
diff --git a/drivers/media/platform/qcom/venus/venc.c b/drivers/media/platform/qcom/venus/venc.c
index 01e3e5ecee9d..2262559c1d64 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -1271,30 +1271,34 @@ static int venc_start_streaming(struct vb2_queue *q, unsigned int count)
 	if (ret)
 		goto error;
 
+	ret = venc_init_session(inst);
+	if (ret)
+		goto put_power;
+
 	ret = venus_pm_acquire_core(inst);
 	if (ret)
 		goto put_power;
 
 	ret = venc_pm_put(inst, true);
 	if (ret)
-		goto error;
+		goto release_core;
 
 	ret = venc_set_properties(inst);
 	if (ret)
-		goto error;
+		goto release_core;
 
 	ret = venc_verify_conf(inst);
 	if (ret)
-		goto error;
+		goto release_core;
 
 	ret = venus_helper_set_num_bufs(inst, inst->num_input_bufs,
 					inst->num_output_bufs, 0);
 	if (ret)
-		goto error;
+		goto release_core;
 
 	ret = venus_helper_vb2_start_streaming(inst);
 	if (ret)
-		goto error;
+		goto release_core;
 
 	inst->enc_state = VENUS_ENC_STATE_ENCODING;
 
@@ -1316,6 +1320,9 @@ static int venc_start_streaming(struct vb2_queue *q, unsigned int count)
 
 	return 0;
 
+release_core:
+	venus_pm_release_core(inst);
+	goto error;
 put_power:
 	venc_pm_put(inst, false);
 error:

-- 
2.53.0

