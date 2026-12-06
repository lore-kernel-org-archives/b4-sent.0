From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 19:55:27 +0100
Subject: [PATCH 1/2] media: qcom: iris: Check V4L2_BUF_FLAG_LAST on empty
 capture buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-iris-drc-fixes-v1-1-3d273c4549a6@gmail.com>
References: <20261206-iris-drc-fixes-v1-0-3d273c4549a6@gmail.com>
In-Reply-To: <20261206-iris-drc-fixes-v1-0-3d273c4549a6@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796583332; l=1355;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=edKZTjVHqmE9kRxnJx7HCMxiq2t0TjH2NaU7KbTv2+Q=;
 b=dXNmx4reBsmMCE4N/OrqZO29/PZFfRNDi2Yl1BqRjYj2ovTraLncrx9BQLLnJrvlbfBwaES5d
 hlNeVnrHnP4Dg9c7KVcCP2wXRqz//fs0Emk5XyMUDUOVDEE55kk5tj0
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iris_hfi_gen2_get_driver_buffer_flags() maps both HFI_BUF_FW_FLAG_LAST and
HFI_BUF_FW_FLAG_PSC_LAST to V4L2_BUF_FLAG_LAST. In
iris_hfi_gen2_handle_output_buffer(), testing only the raw
HFI_BUF_FW_FLAG_LAST bit flags zero-byte DRC drain buffers carrying
HFI_BUF_FW_FLAG_PSC_LAST with V4L2_BUF_FLAG_ERROR.

Check the translated V4L2_BUF_FLAG_LAST flag in buf->flags instead.

Fixes: 17f2a485ca67 ("media: iris: implement vb2 ops for buf_queue and firmware response")
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
 drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c b/drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c
index f0782c4b1..2cc310c6f 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen2_response.c
@@ -391,7 +391,7 @@ static int iris_hfi_gen2_handle_output_buffer(struct iris_inst *inst,
 	buf->flags = iris_hfi_gen2_get_driver_buffer_flags(inst, hfi_buffer->flags);
 
 	if (!buf->data_size && inst->state == IRIS_INST_STREAMING &&
-	    !(hfi_buffer->flags & HFI_BUF_FW_FLAG_LAST)) {
+	    !(buf->flags & V4L2_BUF_FLAG_LAST)) {
 		buf->flags |= V4L2_BUF_FLAG_ERROR;
 	}
 

-- 
2.56.1

