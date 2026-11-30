From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Mon, 30 Nov 2026 22:02:37 +0900
Subject: [PATCH 6/7] media: s5p-mfc: allow subscribing to control events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-s5p-mfc-seek-v1-6-6787e278c1d1@docomonet.jp>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796043786; l=2777;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=RC+cS2cTY8rL1uY5/fx0QAFsFCV3EPdEC0gbRC8YdMo=;
 b=emxRjAhn66AD5YGmblecrKaptVOFn9C/0B0qdYYvmpN1utdv3B1JoX2tqdAeC+QB9pDJ7uxjv
 omFfq3LaH3HCD3xnUjSCFCfrlmyMVKLvuvFdnwZuiqghmbTjBBJphdf
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The decoder has controls, but vidioc_subscribe_event() only accepts
V4L2_EVENT_EOS and V4L2_EVENT_SOURCE_CHANGE, so subscribing to control
events fails with -EINVAL. v4l2-compliance reports:

  fail: v4l2-test-controls.cpp(1128): subscribe event for control 'User Controls' failed
  test VIDIOC_(UN)SUBSCRIBE_EVENT/DQEVENT: FAIL
  fail: v4l2-test-time32-64.cpp(141): doioctl(node, VIDIOC_SUBSCRIBE_EVENT, &sub)
  test TIME32/64: FAIL

Handle V4L2_EVENT_CTRL with v4l2_ctrl_subscribe_event(). The file
handle already points to the control handler of the context.

Control events are removed in v4l2_fh_exit(), which looks up the
controls in the handler, so free the control handler after
v4l2_fh_exit() in s5p_mfc_release(). Otherwise closing the device after
subscribing to a control event uses the freed handler:

  WARNING: kernel/locking/mutex.c:625 at __mutex_lock+0xba8/0x1088
  DEBUG_LOCKS_WARN_ON(lock->magic != lock)
   v4l2_ctrl_find [videodev] from v4l2_ctrl_del_event+0x1c/0x78 [videodev]
   ...
   v4l2_fh_exit [videodev] from s5p_mfc_release+0xfc/0x25c [s5p_mfc]

Tested on an ODROID-XU4 (Exynos5422) with Kodi/FFmpeg and
v4l2-compliance 1.32.0 on a 7.3.4 kernel (LibreELEC).

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c     | 2 +-
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c | 2 ++
 2 files changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
index ea0fbf970340..0450c762e5ac 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc.c
@@ -1018,11 +1018,11 @@ static int s5p_mfc_release(struct file *file)
 	}
 	if (dev)
 		dev->ctx[ctx->num] = NULL;
-	s5p_mfc_dec_ctrls_delete(ctx);
 	v4l2_fh_del(&ctx->fh, file);
 	/* vdev is gone if dev is null */
 	if (dev)
 		v4l2_fh_exit(&ctx->fh);
+	s5p_mfc_dec_ctrls_delete(ctx);
 	kfree(ctx);
 	mfc_debug_leave();
 	if (dev)
diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
index 99df8f5e36c8..6b52617254d9 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
@@ -939,6 +939,8 @@ static int vidioc_subscribe_event(struct v4l2_fh *fh,
 		return v4l2_event_subscribe(fh, sub, 2, NULL);
 	case V4L2_EVENT_SOURCE_CHANGE:
 		return v4l2_src_change_event_subscribe(fh, sub);
+	case V4L2_EVENT_CTRL:
+		return v4l2_ctrl_subscribe_event(fh, sub);
 	default:
 		return -EINVAL;
 	}

-- 
2.43.0

