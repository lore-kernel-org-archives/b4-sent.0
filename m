From: Alexandre Rapaille <alexandre@rapaille.org>
Date: Wed, 30 Dec 2026 12:24:23 +0100
Subject: [PATCH v3 2/5] media: iris: don't flush the Gen1 firmware after
 every drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iris-gen1-seq-unchanged-v3-2-789b0ff1effa@rapaille.org>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798629862; l=4497;
 i=alexandre@rapaille.org; s=20261217; h=from:subject:message-id;
 bh=APb2SSb5cIU+FdaZx82X0MouSXEQRXMXKOkJmEUEO1s=;
 b=dVIMkBMVi3FBQ66eXHZcetM7mPotpshbUpxBgrP3r8b7JgqZaIyr668bLOSltpd3NNVuXDCdb
 +roTqqMZ90VAxmXQ9z2YeoOXD2064VB/tpqAwuQUE1hWejbfS7hjzE8
X-Developer-Key: i=alexandre@rapaille.org; a=ed25519;
 pk=SaLC/j5p+yNXMkrUy/JE8hQ/gRhbC7dbu+v3DWxafn8=
X-Endpoint-Received: by B4 Relay for alexandre@rapaille.org/20261217 with auth_id=1906
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

At the end of a drain the driver flushes the Gen1 firmware, which hands
back all its picture buffers, the DPBs included. When the client resumes
with V4L2_DEC_CMD_START, nobody queues the DPBs again. The firmware has
nothing to decode into, and the client waits forever for the next frame.

The flush gave the client an empty buffer for the LAST flag. Since commit
8172f57746d6 ("media: iris: Fix missing LAST flag handling during drain")
the buffer that ends the drain carries the flag itself, so the flush is
only needed when the drain ends without a client buffer.

Agatti always ended a drain with a client buffer, except when the EOS
address was changed to 0. A similar case was reported on SM8250 [1]. Flush
only then, and don't treat such an end as an error. Match the client's
buffers by address too, as the tag of a missing buffer can be a valid one.
V4L2_DEC_CMD_START still doesn't work after such an end: the client got an
error before, now it waits.

This also avoids a firmware hang on Agatti, where HEVC stopped answering
the flush after a few hundred to a few thousand quick drains.

The encoder shares this code and marks its LAST buffer the same way. Its
clients just no longer get empty buffers back after a drain.

Fixes: d09100763bed ("media: iris: add support for drain sequence")
Cc: stable@vger.kernel.org # 6.18+
Link: https://lore.kernel.org/r/179861919574.6276.15289203165597266442@163.com # [1]
Signed-off-by: Alexandre Rapaille <alexandre@rapaille.org>
---
 .../platform/qcom/iris/iris_hfi_gen1_response.c    | 48 ++++++++++++++--------
 1 file changed, 31 insertions(+), 17 deletions(-)

diff --git a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
index ffa98139f0eb..ef753f9dbab1 100644
--- a/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
+++ b/drivers/media/platform/qcom/iris/iris_hfi_gen1_response.c
@@ -405,6 +405,8 @@ static void iris_hfi_gen1_session_ftb_done(struct iris_inst *inst, void *packet)
 	u64 timestamp_us = 0;
 	bool found = false;
 	u32 flags = 0;
+	bool is_dpb;
+	int ret;
 
 	if (inst->domain == DECODER) {
 		timestamp_hi = uncom_pkt->time_stamp_hi;
@@ -424,21 +426,9 @@ static void iris_hfi_gen1_session_ftb_done(struct iris_inst *inst, void *packet)
 		offset = com_pkt->offset;
 	}
 
-	if ((hfi_flags & HFI_BUFFERFLAG_EOS) && !filled_len) {
-		reinit_completion(&inst->flush_completion);
-
-		flush_pkt.shdr.hdr.size = sizeof(struct hfi_session_flush_pkt);
-		flush_pkt.shdr.hdr.pkt_type = HFI_CMD_SESSION_FLUSH;
-		flush_pkt.shdr.session_id = inst->session_id;
-		flush_pkt.flush_type = HFI_FLUSH_OUTPUT;
-		if (!iris_hfi_queue_cmd_write(core, &flush_pkt, flush_pkt.shdr.hdr.size))
-			inst->flush_responses_pending++;
-
-		iris_inst_sub_state_change_drain_last(inst);
-	}
-
-	if (iris_split_mode_enabled(inst) && inst->domain == DECODER &&
-	    uncom_pkt->stream_id == 0) {
+	is_dpb = inst->domain == DECODER && iris_split_mode_enabled(inst) &&
+		 uncom_pkt->stream_id == 0;
+	if (is_dpb) {
 		buffers = &inst->buffers[BUF_DPB];
 		if (!buffers)
 			goto error;
@@ -463,14 +453,38 @@ static void iris_hfi_gen1_session_ftb_done(struct iris_inst *inst, void *packet)
 				continue;
 
 			found = (buf->index == output_tag &&
-				 buf->data_offset == offset);
+				 buf->data_offset == offset &&
+				 (inst->domain == ENCODER ||
+				  buf->device_addr == uncom_pkt->packet_buffer));
 
 			if (found)
 				break;
 		}
 	}
-	if (!found)
+
+	if ((hfi_flags & HFI_BUFFERFLAG_EOS) && !filled_len) {
+		ret = iris_inst_sub_state_change_drain_last(inst);
+
+		/* No client buffer to carry the LAST flag, flush to get one back */
+		if (!ret && (is_dpb || !found)) {
+			reinit_completion(&inst->flush_completion);
+
+			flush_pkt.shdr.hdr.size = sizeof(struct hfi_session_flush_pkt);
+			flush_pkt.shdr.hdr.pkt_type = HFI_CMD_SESSION_FLUSH;
+			flush_pkt.shdr.session_id = inst->session_id;
+			flush_pkt.flush_type = HFI_FLUSH_OUTPUT;
+			if (iris_hfi_queue_cmd_write(core, &flush_pkt, flush_pkt.shdr.hdr.size))
+				goto error;
+			inst->flush_responses_pending++;
+		}
+	}
+
+	if (!found) {
+		/* The end of a drain may come without a buffer, and more than once */
+		if (inst->domain == DECODER && !filled_len && iris_drain_pending(inst))
+			return;
 		goto error;
+	}
 
 	buf->data_offset = offset;
 	buf->data_size = filled_len;

-- 
2.43.0

