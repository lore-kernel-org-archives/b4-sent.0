From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 19:55:28 +0100
Subject: [PATCH 2/2] media: qcom: iris: Do not queue V4L2_EVENT_EOS during
 DRC drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-iris-drc-fixes-v1-2-3d273c4549a6@gmail.com>
References: <20261206-iris-drc-fixes-v1-0-3d273c4549a6@gmail.com>
In-Reply-To: <20261206-iris-drc-fixes-v1-0-3d273c4549a6@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796583332; l=2181;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=8LVRgK3Wdg17GBCtg5wCWZZHC+lbxFMd+X6o1ED2DqE=;
 b=eafxEIisHyKtpx7CjiJQgwljVpyPDl3ZRZ7INHblNhkQjuurTTlmoQHn7j6YY/DqA9cLF5KNX
 e6q2MXxey32Db+WkLjbICLE4Zv2FPeGx/e1eJA/YoM0j69FbTWWaMWE
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Per the V4L2 stateful decoder specification, userspace distinguishes a
Dynamic Resolution Change from an End of Stream after dequeuing a buffer
with V4L2_BUF_FLAG_LAST by checking whether V4L2_EVENT_SOURCE_CHANGE or
V4L2_EVENT_EOS is pending. Queuing V4L2_EVENT_EOS while
IRIS_INST_SUB_DRC_LAST is set causes clients to treat a mid-stream
resolution change as EOF.

Skip queuing V4L2_EVENT_EOS when IRIS_INST_SUB_DRC_LAST is set in
iris_vb2_buffer_done() and iris_vb2_buf_queue().

Fixes: 17f2a485ca67 ("media: iris: implement vb2 ops for buf_queue and firmware response")
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/iris/iris_buffer.c | 3 ++-
 drivers/media/platform/qcom/iris/iris_vb2.c    | 3 ++-
 2 files changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/iris/iris_buffer.c b/drivers/media/platform/qcom/iris/iris_buffer.c
index eb8de60c1..924a72430 100644
--- a/drivers/media/platform/qcom/iris/iris_buffer.c
+++ b/drivers/media/platform/qcom/iris/iris_buffer.c
@@ -916,7 +916,8 @@ int iris_vb2_buffer_done(struct iris_inst *inst, struct iris_buffer *buf)
 		if (!v4l2_m2m_has_stopped(m2m_ctx)) {
 			const struct v4l2_event ev = { .type = V4L2_EVENT_EOS };
 
-			v4l2_event_queue_fh(&inst->fh, &ev);
+			if (!(inst->sub_state & IRIS_INST_SUB_DRC_LAST))
+				v4l2_event_queue_fh(&inst->fh, &ev);
 			v4l2_m2m_mark_stopped(m2m_ctx);
 		}
 		inst->last_buffer_dequeued = true;
diff --git a/drivers/media/platform/qcom/iris/iris_vb2.c b/drivers/media/platform/qcom/iris/iris_vb2.c
index 8faf709c2..fff84a03a 100644
--- a/drivers/media/platform/qcom/iris/iris_vb2.c
+++ b/drivers/media/platform/qcom/iris/iris_vb2.c
@@ -325,7 +325,8 @@ void iris_vb2_buf_queue(struct vb2_buffer *vb2)
 			vb2_set_plane_payload(vb2, 0, 0);
 			v4l2_m2m_buf_done(vbuf, VB2_BUF_STATE_DONE);
 			if (!v4l2_m2m_has_stopped(m2m_ctx)) {
-				v4l2_event_queue_fh(&inst->fh, &eos);
+				if (!(inst->sub_state & IRIS_INST_SUB_DRC_LAST))
+					v4l2_event_queue_fh(&inst->fh, &eos);
 				v4l2_m2m_mark_stopped(m2m_ctx);
 			}
 			inst->last_buffer_dequeued = true;

-- 
2.56.1

