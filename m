From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:47 +0800
Subject: [PATCH v2 3/6] media: i2c: it6625: keep the HPD work disabled on
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-3-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=1180;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=5ytO3l3SwtgxFnOlSyfpdId2/Q+k8uPFfXhV6IPB/sE=;
 b=kYXhPhYrefNSS8RA/tCCSN/XDzQNI7eQjLdbZHo8qTJwvmliqVMXrt/yL5pCwvCKit7JevMO7
 RoUO36W72KFC5GkUaj0/0NunVrpTHB5YR1YKT5BzXBb4eJ7wUW/IiZh
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

it6625_remove() cancels hpd_delayed_work before it unregisters the
subdev. A VIDIOC_S_EDID that arrives in between calls
it6625_enable_hpd(), which queues the work again, and the work then
runs after remove has returned and the device data has been freed.

Use disable_delayed_work_sync() so that the work can't be queued again
once remove has stopped it.

Fixes: 142e5f00bd57 ("media: i2c: add driver for ITE IT6625/IT6626")
Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index 34d3c44d1b30e39f9870e9da63658e2c4666a35e..f54f6c561b25f7805052eae21ac78011a8c83b3d 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -3176,7 +3176,7 @@ static void it6625_remove(struct i2c_client *client)
 		timer_shutdown_sync(&it6625->timer);
 
 	cancel_work_sync(&it6625->polling_work);
-	cancel_delayed_work_sync(&it6625->hpd_delayed_work);
+	disable_delayed_work_sync(&it6625->hpd_delayed_work);
 
 	v4l2_async_unregister_subdev(sd);
 	v4l2_device_unregister_subdev(sd);

-- 
2.34.1

