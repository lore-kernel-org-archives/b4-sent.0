From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:30:06 +0400
Subject: [PATCH] drm/bridge: anx7625: Disable the HPD IRQ before destroying
 its workqueue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d31-v1-1-02c6e8706e18@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVphwiuIha0U8YC6SAScXfF8
 kv+9y4QCkwCdXJBoIOFlznCpAnYsZsHUuyiATUWxmClBFflMqOyvMTOWu/KXkOs10Cez++paX/
 L3k9kt3cO9/0AdlYTXGsAAAA=
X-Change-ID: 20261129-s2p-d31-3482accfd8b0
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Xin Ji <xji@analogixsemi.com>, Sam Ravnborg <sam@ravnborg.org>
Cc: dri-devel@lists.freedesktop.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937428; l=1677;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=rQ51S/3auENcvoKjNimQCQRx/5btuRR0yyDkOvT2gBM=;
 b=gNrGHCzEM49pSMDAo65spKrmboh40vNfLnh5qPsSynnwzxmvqJDmPARBMR1nWvCykh02bGc4V
 9uAZ1pwzjnRCYjRl5ctYcBmv6RKXv94cuEc91TFesaPdxrsnz3RrxI/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The HPD interrupt is requested with devm_request_threaded_irq(), so it
is only freed after anx7625_i2c_remove() returns. The remove callback
destroys the workqueue that the interrupt handler queues work on while
the interrupt is still enabled. An HPD edge in that window makes
anx7625_intr_hpd_isr() call queue_work() on a destroyed workqueue.

Disable the interrupt before the workqueue is destroyed. disable_irq()
also waits for a running handler to finish.

Fixes: 8bdfc5dae4e3 ("drm/bridge: anx7625: Add anx7625 MIPI DSI/DPI to DP")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/gpu/drm/bridge/analogix/anx7625.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/bridge/analogix/anx7625.c b/drivers/gpu/drm/bridge/analogix/anx7625.c
index c3af88e14f8b..f217eedab4b9 100644
--- a/drivers/gpu/drm/bridge/analogix/anx7625.c
+++ b/drivers/gpu/drm/bridge/analogix/anx7625.c
@@ -2977,8 +2977,10 @@ static void anx7625_i2c_remove(struct i2c_client *client)
 
 	drm_bridge_remove(&platform->bridge);
 
-	if (platform->pdata.intp_irq)
+	if (platform->pdata.intp_irq) {
+		disable_irq(platform->pdata.intp_irq);
 		destroy_workqueue(platform->workqueue);
+	}
 
 	if (platform->hdcp_workqueue) {
 		cancel_delayed_work(&platform->hdcp_work);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d31-3482accfd8b0

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

