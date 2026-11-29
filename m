From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:31:23 +0400
Subject: [PATCH] ASoC: imx-pcm-rpmsg: Destroy the workqueue after the
 component is gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d102-v1-1-3e8ad20db1b9@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAQBCF4VfRXNsyQ1u8ilywOxgXaAcpeXeLy
 6/+cy5QDsIKVXJB4ENUljkC0wTc2M4DG/HRQBlZRCqN0mo8ZmRyKrHIHTvqLcR8DdzL+V3VzW/
 du4nd9u7hvh8f85QybAAAAA==
X-Change-ID: 20261129-s2p-d102-329143cec2f6
To: Shengjiu Wang <shengjiu.wang@gmail.com>, Xiubo Li <Xiubo.Lee@gmail.com>, 
 Fabio Estevam <festevam@gmail.com>, Nicolin Chen <nicoleotsuka@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Frank Li <Frank.Li@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>
Cc: Shengjiu Wang <shengjiu.wang@nxp.com>, linux-sound@vger.kernel.org, 
 linuxppc-dev@lists.ozlabs.org, imx@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937484; l=3503;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=t9WKqhqtxAjT1D9micbQtDx7yLuoTVRocuvK8Sc7Wjo=;
 b=Z7iMnnpL1xG1hVJj/EHDckCRk3zJnI4xl1gVl4lDKXeB5P0BBUQnt+f1oLttJhgVGWG3jndMA
 QyFekvvk7nPBXaSha7DI1fvBrqB6oHy/zcOhTjzGTKZj7PHgsVZL1GV
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The component is registered with devm_snd_soc_register_component(), but
the workqueue used to send messages to the remote core is destroyed by
hand in remove(). devres unregisters the component only after remove()
has returned, which unbinds the card and closes any stream that is
still open. Stopping and freeing that stream goes through
imx_rpmsg_insert_workqueue() and imx_rpmsg_pcm_hw_free(), which call
queue_work() and flush_workqueue() on the workqueue that was already
destroyed.

Allocate the workqueue with devm_alloc_ordered_workqueue() before the
component is registered, so devres destroys it after the component is
gone, and drop remove() and the error path that are no longer needed.

Fixes: 3c00eceb2a53 ("ASoC: imx-pcm-rpmsg: Add platform driver for audio base on rpmsg")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 sound/soc/fsl/imx-pcm-rpmsg.c | 36 +++++++++---------------------------
 1 file changed, 9 insertions(+), 27 deletions(-)

diff --git a/sound/soc/fsl/imx-pcm-rpmsg.c b/sound/soc/fsl/imx-pcm-rpmsg.c
index 6852f49a18ad..266ce3b3d333 100644
--- a/sound/soc/fsl/imx-pcm-rpmsg.c
+++ b/sound/soc/fsl/imx-pcm-rpmsg.c
@@ -696,7 +696,7 @@ static void imx_rpmsg_pcm_work(struct work_struct *work)
 static int imx_rpmsg_pcm_probe(struct platform_device *pdev)
 {
 	struct rpmsg_info *info;
-	int ret, i;
+	int i;
 
 	info = devm_kzalloc_obj(&pdev->dev, *info);
 	if (!info)
@@ -707,10 +707,11 @@ static int imx_rpmsg_pcm_probe(struct platform_device *pdev)
 	info->rpdev = container_of(pdev->dev.parent, struct rpmsg_device, dev);
 	info->dev = &pdev->dev;
 	/* Setup work queue */
-	info->rpmsg_wq = alloc_ordered_workqueue(info->rpdev->id.name,
-						 WQ_HIGHPRI |
-						 WQ_UNBOUND |
-						 WQ_FREEZABLE);
+	info->rpmsg_wq = devm_alloc_ordered_workqueue(&pdev->dev,
+						      info->rpdev->id.name,
+						      WQ_HIGHPRI |
+						      WQ_UNBOUND |
+						      WQ_FREEZABLE);
 	if (!info->rpmsg_wq) {
 		dev_err(&pdev->dev, "workqueue create failed\n");
 		return -ENOMEM;
@@ -740,27 +741,9 @@ static int imx_rpmsg_pcm_probe(struct platform_device *pdev)
 	spin_lock_init(&info->lock[RX]);
 	spin_lock_init(&info->wq_lock);
 
-	ret = devm_snd_soc_register_component(&pdev->dev,
-					      &imx_rpmsg_soc_component,
-					      NULL, 0);
-	if (ret)
-		goto fail;
-
-	return 0;
-
-fail:
-	if (info->rpmsg_wq)
-		destroy_workqueue(info->rpmsg_wq);
-
-	return ret;
-}
-
-static void imx_rpmsg_pcm_remove(struct platform_device *pdev)
-{
-	struct rpmsg_info *info = platform_get_drvdata(pdev);
-
-	if (info->rpmsg_wq)
-		destroy_workqueue(info->rpmsg_wq);
+	return devm_snd_soc_register_component(&pdev->dev,
+					       &imx_rpmsg_soc_component,
+					       NULL, 0);
 }
 
 static int imx_rpmsg_pcm_runtime_resume(struct device *dev)
@@ -832,7 +815,6 @@ MODULE_DEVICE_TABLE(platform, imx_rpmsg_pcm_id_table);
 
 static struct platform_driver imx_pcm_rpmsg_driver = {
 	.probe  = imx_rpmsg_pcm_probe,
-	.remove = imx_rpmsg_pcm_remove,
 	.id_table = imx_rpmsg_pcm_id_table,
 	.driver = {
 		.name = IMX_PCM_DRV_NAME,

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d102-329143cec2f6

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

