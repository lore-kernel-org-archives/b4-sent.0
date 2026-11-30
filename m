From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Mon, 30 Nov 2026 22:02:35 +0900
Subject: [PATCH 4/7] media: s5p-mfc: keep the remaining capture buffers
 queued after a drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-s5p-mfc-seek-v1-4-6787e278c1d1@docomonet.jp>
References: <20261130-s5p-mfc-seek-v1-0-6787e278c1d1@docomonet.jp>
In-Reply-To: <20261130-s5p-mfc-seek-v1-0-6787e278c1d1@docomonet.jp>
To: Marek Szyprowski <m.szyprowski@samsung.com>, 
 Andrzej Hajda <andrzej.hajda@intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Kyngmin Park <kyungmin.park@samsung.com>, 
 Kamil Debski <k.debski@samsung.com>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-arm-kernel@lists.infradead.org, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Shigeaki Asai <y-asai.0816@docomonet.jp>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796043786; l=2631;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=s5D+1eDcAfvFb7311NdcEo5yNSvI6zQEcI936e+AkH0=;
 b=HtS7ZxfdDt5L6CWcs9y295HawM9ixxjRuaAZ7hbUnSH3UoLhU4npj/epGYr7W1ZEhrDmkDodW
 XyQaB4/Atz9AE4lTB/3fv2OtLcmqvz4/mFdiFfigGDw1DWDsMWBfezk
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When all frames have been extracted at the end of a drain, the driver
returns every queued capture buffer empty and marked with
V4L2_BUF_FLAG_LAST. The stateful decoder interface only expects a
single buffer marked with V4L2_BUF_FLAG_LAST. Clients such as FFmpeg
stop dequeuing after that buffer, so the other buffers are not queued
again and decoding stalls after V4L2_DEC_CMD_START because fewer than
pb_count buffers are available.

Return only one buffer at the end of a drain and keep the others queued.
On a resolution change all buffers are still returned, as they have to
be reallocated.

Tested on an ODROID-XU4 (Exynos5422) with Kodi/FFmpeg on a 7.3.4
kernel (LibreELEC).

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Fixes: 52722ca8c532 ("[media] s5p-mfc: Set last buffer flag")
Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c | 15 ++++++++++++---
 1 file changed, 12 insertions(+), 3 deletions(-)

diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
index 03e7eac8d1f7..ea0fbf970340 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
@@ -222,7 +222,8 @@ static void s5p_mfc_watchdog_worker(struct work_struct *work)
 		mutex_unlock(&dev->mfc_mutex);
 }
 
-static void s5p_mfc_handle_frame_all_extracted(struct s5p_mfc_ctx *ctx)
+static void s5p_mfc_handle_frame_all_extracted(struct s5p_mfc_ctx *ctx,
+					       bool return_all)
 {
 	struct s5p_mfc_buf *dst_buf;
 	struct s5p_mfc_dev *dev = ctx->dev;
@@ -250,6 +251,14 @@ static void s5p_mfc_handle_frame_all_extracted(struct s5p_mfc_ctx *ctx)
 
 		ctx->dec_dst_flag &= ~(1 << dst_buf->b->vb2_buf.index);
 		vb2_buffer_done(&dst_buf->b->vb2_buf, VB2_BUF_STATE_DONE);
+
+		/*
+		 * At the end of a drain only one buffer is needed to signal
+		 * the last buffer. Keep the others queued so that they can be
+		 * used when decoding is restarted.
+		 */
+		if (!return_all)
+			break;
 	}
 }
 
@@ -409,13 +418,13 @@ static void s5p_mfc_handle_frame(struct s5p_mfc_ctx *ctx,
 					V4L2_EVENT_SRC_CH_RESOLUTION,
 			};
 
-			s5p_mfc_handle_frame_all_extracted(ctx);
+			s5p_mfc_handle_frame_all_extracted(ctx, true);
 			ctx->state = MFCINST_RES_CHANGE_END;
 			v4l2_event_queue_fh(&ctx->fh, &ev_src_ch);
 
 			goto leave_handle_frame;
 		} else {
-			s5p_mfc_handle_frame_all_extracted(ctx);
+			s5p_mfc_handle_frame_all_extracted(ctx, false);
 		}
 	}
 

-- 
2.43.0

