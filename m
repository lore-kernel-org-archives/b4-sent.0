From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 30 Dec 2026 12:24:25 +0100
Subject: [PATCH v3 4/5] media: iris: refuse decoder and encoder commands
 after a session error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-4-789b0ff1effa@rapaille.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=1475;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=WvS2SIleRcTNTXxJnv8c+itgv+dsLruGSYZua3U9N54=;
 b=iFbBzbN53UVE4iZ9BwQs9yrpEWg7h0UxIeEqGoIcz1RNAcvZfA1VugPs2P+Aas0C5fXJW1VPj
 dx+FrtQTxrQBI0hiJdIcFCknFuQ8r83g8XIFxemCXQn6FBTMLRJqvTD
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a session error, V4L2_DEC_CMD_STOP returned 0 but the LAST buffer
never came, so the client waited forever. V4L2_DEC_CMD_START can't resume
a broken session either.

Refuse the commands in the error state.

Fixes: d09100763bed ("media: iris: add support for drain sequence")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>

---
Dmitry Baryshkov's series has the same change and was posted first
(13/26). It is here so that this series works without his. If his goes in
first, I'll rebase and drop it.

Link: https://lore.kernel.org/r/20261218-iris-gen1-fixes-v2-13-5eaaf1d8b652@oss.qualcomm.com
---
 drivers/media/platform/qcom/iris/iris_state.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/iris_state.c b/drivers/media/platform/qcom/iris/iris_state.c
index dbf17faff29d..ee62947c2b36 100644
--- a/drivers/media/platform/qcom/iris/iris_state.c
+++ b/drivers/media/platform/qcom/iris/iris_state.c
@@ -267,6 +267,9 @@ bool iris_allow_cmd(struct iris_inst *inst, u32 cmd)
 	struct vb2_queue *src_q = v4l2_m2m_get_src_vq(inst->m2m_ctx);
 	struct vb2_queue *dst_q = v4l2_m2m_get_dst_vq(inst->m2m_ctx);
 
+	if (inst->state == IRIS_INST_ERROR)
+		return false;
+
 	if (cmd == V4L2_DEC_CMD_START || cmd == V4L2_ENC_CMD_START) {
 		if (vb2_is_streaming(src_q) || vb2_is_streaming(dst_q))
 			if (iris_drc_pending(inst) || iris_drain_pending(inst))

-- 
2.43.0

