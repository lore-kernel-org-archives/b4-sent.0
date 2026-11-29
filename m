From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:28:53 +0400
Subject: [PATCH] power: reset: ep93xx: Use
 devm_register_sys_off_handler(RESTART)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-d72-v1-1-3c6bf692bcd8@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDVph1S4iljQDsYC6SAScXfF8
 kv+9y4QCkwCVXJBoIOFlznCpAm4sZ0HUuyjATVaY7BUgqvyBSpryzYnnZHHHmK9Bur5/J7q5rf
 s3URue+dw3w9d5DE5awAAAA==
X-Change-ID: 20261129-s2p-d72-669a4e03ed2f
To: Sebastian Reichel <sre@kernel.org>, Vinod Koul <vkoul@kernel.org>, 
 Nikita Shubin <nikita.shubin@maquefel.me>, Arnd Bergmann <arnd@arndb.de>
Cc: linux-pm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937334; l=2340;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=pn7gwePhVwOIXM7SLpA6shA99QYzz22oSw3N9KPoiy0=;
 b=H5innXaQEWabp7X2pTgcjCs17FKgDLFh+o6dqcSLBB2lrywXBC4MBc3rIRkILr1lnF9cXEz22
 5z6nAr0nUGyBQISURCgV6AI6+KuTUCWKfefCZ7YZm7WRVzpfNZWM8Bw
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver registers its restart handler but never unregisters it:
there is no remove callback and the notifier block lives in the
devm-allocated private data. After the auxiliary device is unbound the
freed notifier stays on the restart handler list, and the next reboot
calls into freed memory.

Use the device-managed registration, which unregisters the handler on
driver unbind. The priority stays at 128.

Fixes: 9fa7cdb4368f ("power: reset: Add a driver for the ep93xx reset")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/power/reset/ep93xx-restart.c | 15 +++++----------
 1 file changed, 5 insertions(+), 10 deletions(-)

diff --git a/drivers/power/reset/ep93xx-restart.c b/drivers/power/reset/ep93xx-restart.c
index 46415a3071e7..eb52e509b211 100644
--- a/drivers/power/reset/ep93xx-restart.c
+++ b/drivers/power/reset/ep93xx-restart.c
@@ -22,14 +22,11 @@
 
 struct ep93xx_restart {
 	struct ep93xx_regmap_adev *aux_dev;
-	struct notifier_block restart_handler;
 };
 
-static int ep93xx_restart_handle(struct notifier_block *this,
-				 unsigned long mode, void *cmd)
+static int ep93xx_restart_handle(struct sys_off_data *data)
 {
-	struct ep93xx_restart *priv =
-		container_of(this, struct ep93xx_restart, restart_handler);
+	struct ep93xx_restart *priv = data->cb_data;
 	struct ep93xx_regmap_adev *aux = priv->aux_dev;
 
 	/* Issue the reboot */
@@ -58,12 +55,10 @@ static int ep93xx_reboot_probe(struct auxiliary_device *adev,
 
 	priv->aux_dev = rdev;
 
-	priv->restart_handler.notifier_call = ep93xx_restart_handle;
-	priv->restart_handler.priority = 128;
-
-	err = register_restart_handler(&priv->restart_handler);
+	err = devm_register_sys_off_handler(dev, SYS_OFF_MODE_RESTART, 128,
+					    ep93xx_restart_handle, priv);
 	if (err)
-		return dev_err_probe(dev, err, "can't register restart notifier\n");
+		return dev_err_probe(dev, err, "can't register restart handler\n");
 
 	return 0;
 }

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d72-669a4e03ed2f

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

