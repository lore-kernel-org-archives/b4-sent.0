From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 30 Dec 2026 12:24:22 +0100
Subject: [PATCH v3 1/5] media: iris: return a LAST buffer for every decoder
 drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-1-789b0ff1effa@rapaille.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=1221;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=33JKx3BnboREpMYDPBUWyFv1QOCmUXrxPDIDvriolnI=;
 b=60jqHxUTNcTSbUitdXpEzb7D9/cX/rj5RdsXzXI/23GCBHoR+v63Jv4E3I7xGUfFzAg9fY0cg
 7/dOftRD42aC4TOh5iEwAA5mpSqhx2AJXUbtfF/QXvJ/y2zXssRzTya
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a client resumes with V4L2_DEC_CMD_START and drains again, the Gen1
firmware reports that it is done, but the driver doesn't set
V4L2_BUF_FLAG_LAST on any buffer. The client never gets a LAST buffer
and waits for one forever.

The driver still remembers the LAST buffer of the first drain in
last_buffer_dequeued. Clear it in iris_vdec_start_cmd(), as the encoder
already does.

Gen2 shares this function. There the firmware marks the LAST buffer
itself, and drains keep working.

Fixes: f15cb8652b4f ("media: iris: Improve last flag handling")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
 drivers/media/platform/qcom/iris/iris_vdec.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/media/platform/qcom/iris/iris_vdec.c b/drivers/media/platform/qcom/iris/iris_vdec.c
index 0dd33ff447bb..cd8ed15dc3ca 100644
--- a/drivers/media/platform/qcom/iris/iris_vdec.c
+++ b/drivers/media/platform/qcom/iris/iris_vdec.c
@@ -534,6 +534,8 @@ int iris_vdec_start_cmd(struct iris_inst *inst)
 		return -EBUSY;
 	}
 
+	inst->last_buffer_dequeued = false;
+
 	return iris_inst_change_sub_state(inst, clear_sub_state, 0);
 }
 

-- 
2.43.0

