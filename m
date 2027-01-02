From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 22:27:15 -0600
Subject: [PATCH v3 3/4] media: venus: keep registeredbufs and re-init
 encoder session on STREAMON
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-venus-hfi3xx-v3-3-723af9df0770@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864032; l=3076;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=6fhtgU1AmaZdkjuzIGD1hwKcCBfLi3kUvTauYmTI4PQ=;
 b=gbM7n2nRfMyMX2eNmWyWEGNhYndN2ltw4JGn9VDWSLJhmnvEFE0841YP6Bq+923mgGTO1mSgM
 UFbeFTebkQ9BppgegXm4ky5TyDUa+A0ZXI1kAx8IOa+a+lmn27vjaq7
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
remove the list reset in venus_helper_vb2_stop_streaming(), and call
venc_init_session() in venc_start_streaming() while runtime PM and
inst->lock are held (a no-op via -EALREADY when already initialized).

Fixes: af2c3834c8ca ("[media] media: venus: adding core part and helper functions")
Fixes: 5f2ca73dcca9 ("media: venus: venc: Init the session only once in queue_setup")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
 drivers/media/platform/qcom/venus/helpers.c | 6 ++----
 drivers/media/platform/qcom/venus/venc.c    | 4 ++++
 2 files changed, 6 insertions(+), 4 deletions(-)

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
index 01e3e5ecee9d..a80a89c86ba8 100644
--- a/drivers/media/platform/qcom/venus/venc.c
+++ b/drivers/media/platform/qcom/venus/venc.c
@@ -1275,6 +1275,10 @@ static int venc_start_streaming(struct vb2_queue *q, unsigned int count)
 	if (ret)
 		goto put_power;
 
+	ret = venc_init_session(inst);
+	if (ret)
+		goto put_power;
+
 	ret = venc_pm_put(inst, true);
 	if (ret)
 		goto error;

-- 
2.53.0

