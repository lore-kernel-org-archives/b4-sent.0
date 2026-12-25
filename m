From: Bin Luo <luob87709@gmail.com>
Subject: [PATCH] media: vidtv: fix teardown order and feed_lock lifecycle
 in vidtv_bridge_remove()
Date: Fri, 25 Dec 2026 12:11:13 +0800
To: "Daniel W. S. Almeida" <dwlsalmeida@gmail.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, stable@vger.kernel.org
Message-Id: <20261225041113.392-1-luob87709@gmail.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798171873; l=3302;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=HpkGuNMH11MYoERbxfeTAL/vjNSpOTXm3y5vPjhjg0s=;
 b=QySr393SGlngWgpC58ttTiZVucKvYwWnTA8k0oJAPuQg0SEJFIqLSyj4LjaKZTzKG+ipIHgQz
 +Zut4Bg0OBACZx64Jb/2K/v6rETbS2SoWEWRItKEyI3PDiqqk1lM9py
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vidtv_bridge_remove() destroys dvb->feed_lock, calls
vidtv_stop_streaming() without holding it, and tears down the frontend,
tuner, and demodulator before dvb_dmxdev_release() stops userspace
demux access.

While a demux file descriptor is still open during unbind, closing it
invokes vidtv_stop_feed() and locks the already destroyed feed_lock
(triggering DEBUG_LOCKS_WARN_ON(lock->magic != lock)).  Starting a feed
on the open demux descriptor after the demodulator has been released
restarts the mux worker against the freed dvb->fe[0] and causes a
slab-use-after-free in vidtv_bridge_on_new_pkts_avail().

Release dmx_dev first, stop any remaining stream under dvb->feed_lock,
then tear down the demux, frontends, media device, DVB adapter, and I2C
adapter before destroying dvb->feed_lock.  Also initialize feed_lock
before vidtv_bridge_dvb_init() exposes the demux device in
vidtv_bridge_probe() and destroy it on the error path.

Fixes: f90cf6079bf6 ("media: vidtv: add a bridge driver")
Fixes: 2af02ccd048b ("media: vidtv: fix uaf in vidtv_bridge_on_new_pkts_avail")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 .../media/test-drivers/vidtv/vidtv_bridge.c   | 26 ++++++++++++-------
 1 file changed, 16 insertions(+), 10 deletions(-)

diff --git a/drivers/media/test-drivers/vidtv/vidtv_bridge.c b/drivers/media/test-drivers/vidtv/vidtv_bridge.c
index 4c98dfb..138995f 100644
--- a/drivers/media/test-drivers/vidtv/vidtv_bridge.c
+++ b/drivers/media/test-drivers/vidtv/vidtv_bridge.c
@@ -577,12 +577,12 @@ static int vidtv_bridge_probe(struct platform_device *pdev)
 	media_device_init(&dvb->mdev);
 #endif
 
+	mutex_init(&dvb->feed_lock);
+
 	ret = vidtv_bridge_dvb_init(dvb);
 	if (ret < 0)
 		goto err_dvb;
 
-	mutex_init(&dvb->feed_lock);
-
 	platform_set_drvdata(pdev, dvb);
 
 #ifdef CONFIG_MEDIA_CONTROLLER_DVB
@@ -602,6 +602,7 @@ err_media_device_register:
 	media_device_cleanup(&dvb->mdev);
 #endif /* CONFIG_MEDIA_CONTROLLER_DVB */
 err_dvb:
+	mutex_destroy(&dvb->feed_lock);
 	kfree(dvb);
 	return ret;
 }
@@ -613,14 +614,14 @@ static void vidtv_bridge_remove(struct platform_device *pdev)
 
 	dvb = platform_get_drvdata(pdev);
 
-#ifdef CONFIG_MEDIA_CONTROLLER_DVB
-	media_device_unregister(&dvb->mdev);
-	media_device_cleanup(&dvb->mdev);
-#endif /* CONFIG_MEDIA_CONTROLLER_DVB */
+	dvb_dmxdev_release(&dvb->dmx_dev);
 
-	mutex_destroy(&dvb->feed_lock);
+	mutex_lock(&dvb->feed_lock);
+	if (dvb->streaming)
+		vidtv_stop_streaming(dvb);
+	mutex_unlock(&dvb->feed_lock);
 
-	vidtv_stop_streaming(dvb);
+	dvb_dmx_release(&dvb->demux);
 
 	for (i = 0; i < NUM_FE; ++i) {
 		dvb_unregister_frontend(dvb->fe[i]);
@@ -629,9 +630,14 @@ static void vidtv_bridge_remove(struct platform_device *pdev)
 		dvb_module_release(dvb->i2c_client_demod[i]);
 	}
 
-	dvb_dmxdev_release(&dvb->dmx_dev);
-	dvb_dmx_release(&dvb->demux);
+#ifdef CONFIG_MEDIA_CONTROLLER_DVB
+	media_device_unregister(&dvb->mdev);
+	media_device_cleanup(&dvb->mdev);
+#endif /* CONFIG_MEDIA_CONTROLLER_DVB */
+
 	dvb_unregister_adapter(&dvb->adapter);
+	i2c_del_adapter(&dvb->i2c_adapter);
+	mutex_destroy(&dvb->feed_lock);
 	dev_info(&pdev->dev, "Successfully removed vidtv\n");
 }
 
-- 
2.43.0


