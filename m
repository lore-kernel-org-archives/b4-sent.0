From: Bin Luo <luob87709@gmail.com>
Subject: [PATCH] media: visl: release m2m context before freeing resources
Date: Fri, 25 Dec 2026 20:27:06 +0800
To: Daniel Almeida <daniel.almeida@collabora.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Hans Verkuil <hverkuil@kernel.org>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-Id: <20261225122706.352-1-luob87709@gmail.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798201626; l=1981;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=EGvlc4+WFbJpgoHivIVday3VeZbnyKozTtCXVqsMXNE=;
 b=sXGkW/iGlWPgGLlPOyzlji3RSJMyPHJaKYtm92pRYWMSPy//EUYSlL1loVEjsDbWhCn4wrUgy
 KtuhtiQGj//DabgtaZmUo5FG/RiilhTZ1d8E+n5q/f78M1BjJUue959
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

visl_release() frees ctx->tpg, removes and exits ctx->fh, and calls
v4l2_ctrl_handler_free(&ctx->hdl) before calling
v4l2_m2m_ctx_release(ctx->fh.m2m_ctx).

v4l2_m2m_ctx_release() waits for any running visl_device_run() job
(which uses ctx->tpg and ctx->hdl) and stops streaming via
visl_stop_streaming() -> visl_queue_cleanup() ->
v4l2_ctrl_request_complete(..., &ctx->hdl). Calling
v4l2_ctrl_handler_free(&ctx->hdl) beforehand destroys ctx->hdl._lock
and causes v4l2_ctrl_request_complete() to lock the destroyed mutex
and re-bind the request to &ctx->hdl right before kfree(ctx). Closing
the media request fd afterwards triggers a slab-use-after-free in
v4l2_ctrl_request_unbind().

Release ctx->fh.m2m_ctx first so all jobs and pending requests finish
while ctx->tpg and ctx->hdl are still valid, then tear down tpg, fh,
and the control handler, matching the unwind order used in visl_open()
and other stateless mem2mem decoders.

Fixes: 0c078e310b6d ("media: visl: add virtual stateless decoder driver")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/media/test-drivers/visl/visl-core.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/media/test-drivers/visl/visl-core.c b/drivers/media/test-drivers/visl/visl-core.c
index 5e9bdd425d4a..f05896a8a579 100644
--- a/drivers/media/test-drivers/visl/visl-core.c
+++ b/drivers/media/test-drivers/visl/visl-core.c
@@ -392,13 +392,13 @@ static int visl_release(struct file *file)
 
 	dprintk(dev, "Releasing instance %p\n", ctx);
 
+	mutex_lock(&dev->dev_mutex);
+	v4l2_m2m_ctx_release(ctx->fh.m2m_ctx);
+	mutex_unlock(&dev->dev_mutex);
 	tpg_free(&ctx->tpg);
 	v4l2_fh_del(&ctx->fh, file);
 	v4l2_fh_exit(&ctx->fh);
 	v4l2_ctrl_handler_free(&ctx->hdl);
-	mutex_lock(&dev->dev_mutex);
-	v4l2_m2m_ctx_release(ctx->fh.m2m_ctx);
-	mutex_unlock(&dev->dev_mutex);
 
 	kfree(ctx->tpg_str_buf);
 	kfree(ctx);
-- 
2.43.0

