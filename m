From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Sat, 12 Dec 2026 11:38:45 +0900
Subject: [PATCH] media: venus: vdec: clear the last buffer flag on START
 after a seek
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-venus-start-after-seek-v1-1-c41166fb89a5@docomonet.jp>
X-B4-Tracking: v=1; b=H4sIALSzHGsC/yXMQQrCQAxG4auUrA04kanoVcTF2P7VKIySTEuh9
 O6Odvkt3lvIYQqnc7OQYVLXd64Iu4a6R8p3sPbVJHtpgwThCXl09pKscBoKjB14cYzhGPt4Okg
 rVOOPYdD5P75cN/t4e6Irvxut6xc+YVfMegAAAA==
X-Change-ID: 20261212-venus-start-after-seek-55175d593262
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Stanimir Varbanov <stanimir.k.varbanov@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 =?utf-8?q?Micha=C5=82_Krawczyk?= <mk@semihalf.com>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Shigeaki Asai <y-asai.0816@docomonet.jp>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797043127; l=3782;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=btHspP6bSdPrrcufqOnS+RRzVprmaGWinxWX8FA+k8k=;
 b=KpMCD1l6sq2JOd2UcKD3y9FxmHKQiaWTEDhNjA+0C68rnzpqBNod//wQmk1YbJ+y8Z2H5m4sG
 b5FKP6rdBfaA9STyzd29fMS2fFxamMh/Aa1kaBrpJ/lk704lSNXF3cF
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If you perform a full drain (receiving the "LAST" buffer) via a STOP
command, followed by a STREAMOFF/STREAMON cycle on the input (OUTPUT)
side, and then issue a START command, the CAPTURE queue's DQBUF operation
will continuously return -EPIPE, resulting in no video frames being
output.

When the "LAST" buffer is received, a last_buffer_dequeued flag is set.
While it is the responsibility of the START command to clear this flag,
the driver only accepts a START command when its state is STOPPED. Since
the STREAMOFF/STREAMON sequence on the OUTPUT side causes the state to
transition from STOPPED to SEEK and then to DECODING, the START command
is ignored, leaving the flag set.

Ensure that the flag is cleared by the START command, provided the system
is not currently in the middle of a drain (DRAIN state). The state
transition logic remains unchanged - it only occurs when the system is in
the STOPPED state.

Affected software is Kodi (which performs a full drain upon seeking,
restarts only the OUTPUT side, and then resumes via a START command).
This issue is not expected to occur with standalone FFmpeg or mpv, as
they do not perform a full drain; GStreamer should follow a different
path, as it stops both queues.

Tested on a Radxa Dragon Q6A (QCS6490) with Kodi on a 7.4-rc6 kernel
with David Heidelberg's following two commits (LibreELEC), playing H.264
and HEVC Main10 content, including seeking and playback to the end.
  commit 0cafce97b45d ("media: venus: vdec: signal EOS with a real buffer")
  commit 0fe422727266 ("media: venus: vdec: Start capture after a seek that streams CAPTURE first")

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Fixes: 50248ad9f190 ("media: venus: dec: Fix handling of the start cmd")
Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
This fix addresses a different issue than the two patches from David
Heidelberg (0cafce97b45d and 0fe422727266) that were merged into
media/next.
While it involves the same function as 0cafce97b45d
(vdec_decoder_cmd()), it modifies a different part of it; as for
0fe422727266, it affects a completely different function.
This fix applies cleanly on top of the media/next branch that
already includes both of those patches.
---
 drivers/media/platform/qcom/venus/vdec.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/vdec.c b/drivers/media/platform/qcom/venus/vdec.c
index 4b8bd5cda2db..b645e51de5a3 100644
--- a/drivers/media/platform/qcom/venus/vdec.c
+++ b/drivers/media/platform/qcom/venus/vdec.c
@@ -608,12 +608,20 @@ vdec_decoder_cmd(struct file *file, void *fh, struct v4l2_decoder_cmd *cmd)
 			inst->drain_active = true;
 		}
 	} else if (cmd->cmd == V4L2_DEC_CMD_START &&
-		   inst->codec_state == VENUS_DEC_STATE_STOPPED) {
+		   inst->codec_state != VENUS_DEC_STATE_DRAIN) {
+		/*
+		 * A completed drain leaves last_buffer_dequeued set on the
+		 * CAPTURE queue. If OUTPUT was streamed off and on in the
+		 * meantime (a seek), the state is no longer STOPPED, but the
+		 * flag still has to be cleared, or every later DQBUF on
+		 * CAPTURE fails with -EPIPE and no frame is ever returned.
+		 */
 		dst_vq = v4l2_m2m_get_vq(inst->fh.m2m_ctx,
 					 V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE);
 		vb2_clear_last_buffer_dequeued(dst_vq);
 
-		inst->codec_state = VENUS_DEC_STATE_DECODING;
+		if (inst->codec_state == VENUS_DEC_STATE_STOPPED)
+			inst->codec_state = VENUS_DEC_STATE_DECODING;
 	}
 
 unlock:

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261212-venus-start-after-seek-55175d593262

Best regards,
--  
Shigeaki Asai <y-asai.0816@docomonet.jp>

