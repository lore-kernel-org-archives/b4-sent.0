From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:56:40 +0400
Subject: [PATCH] power: supply: ab8500_btemp: cancel the periodic work on
 unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d93-v1-1-573698a80884@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqAIBCF4avErBPUQKirRIvUqaaFiVMRSHfPa
 vnB/14GxkTI0FUZEp7EtIUCVVfgljHMKMgXg5baKKVbwToK3zZilGg9WqeMNFDqmHCi63vqh99
 82BXd/s7hvh/+IqIZawAAAA==
X-Change-ID: 20261129-s2p-d93-a0ebdebc1606
To: Linus Walleij <linusw@kernel.org>, Sebastian Reichel <sre@kernel.org>, 
 Arun Murthy <arun.murthy@stericsson.com>, 
 Anton Vorontsov <anton.vorontsov@linaro.org>
Cc: linux-pm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079401; l=2115;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=K63T2WoTv0/9jzyzTLsDafH+noP3+/KpN9yihJe4WL8=;
 b=r21Tqd9Ljax8mDA43OqJ5Nm44i3Zc8B2vmc5fETxUffTPmn2ydW0r/k1ENSA0PANEom7a5oYu
 EL2aza43EpbBrF4oKkvtLBkooq1Ca54N+GhpRhaifPy8exUdXMU/X5k
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ab8500_btemp_unbind() destroys btemp_wq while btemp_periodic_work is
still armed: the work requeues itself on every run, so a timer is
always pending once bind has started the measurements. When the timer
fires it queues the work on the destroyed workqueue, and after removal
of the driver the timer, which is embedded in the freed driver data, is
still pending.

Cancel the periodic work before destroying the workqueue and clear the
pointer, so that an external power change after unbind does not queue
on the destroyed workqueue either. A change that races with unbind
itself is not covered.

Fixes: 1f855824757e ("ab8500-btemp: AB8500 battery temperature driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/power/supply/ab8500_btemp.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/power/supply/ab8500_btemp.c b/drivers/power/supply/ab8500_btemp.c
index ea9dec3135fc..be5118b566fe 100644
--- a/drivers/power/supply/ab8500_btemp.c
+++ b/drivers/power/supply/ab8500_btemp.c
@@ -456,7 +456,7 @@ static void ab8500_btemp_periodic(struct ab8500_btemp *di,
 	 */
 	cancel_delayed_work_sync(&di->btemp_periodic_work);
 
-	if (enable)
+	if (enable && di->btemp_wq)
 		queue_delayed_work(di->btemp_wq, &di->btemp_periodic_work, 0);
 }
 
@@ -675,8 +675,10 @@ static void ab8500_btemp_unbind(struct device *dev, struct device *master,
 {
 	struct ab8500_btemp *di = dev_get_drvdata(dev);
 
-	/* Delete the work queue */
+	/* Stop the periodic measurement and delete the work queue */
+	cancel_delayed_work_sync(&di->btemp_periodic_work);
 	destroy_workqueue(di->btemp_wq);
+	di->btemp_wq = NULL;
 }
 
 static const struct component_ops ab8500_btemp_component_ops = {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d93-a0ebdebc1606

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

