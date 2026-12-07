From: Junyi Zhao <junyi.zhao@amlogic.com>
Date: Mon, 07 Dec 2026 17:23:44 +0800
Subject: [PATCH] i3c: master: svc: fix clock balance when runtime PM is
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-i3c-bug-fix-v1-1-01a303d92417@amlogic.com>
X-B4-Tracking: v=1; b=H4sIAB97FmsC/yXMyw5AMBCF4VeRWZuEatxeRSx0TBkLpEUk4t0Vy
 +8k57/AsxP2UEcXOD7EyzIHpHEENHbzwCh9MKhE5alKCpSM0OwDWjmxIk2q16azJUF4rI7D/NW
 a9rffzcS0vQm47wfugqy1bwAAAA==
X-Change-ID: 20261207-i3c-bug-fix-9c4c2d4baf8c
To: Miquel Raynal <miquel.raynal@bootlin.com>, Frank Li <Frank.Li@nxp.com>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Clark Wang <xiaoning.wang@nxp.com>, Jun Li <jun.li@nxp.com>
Cc: linux-i3c@lists.infradead.org, imx@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Junyi Zhao <junyi.zhao@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635424; l=1605;
 i=junyi.zhao@amlogic.com; s=20260924; h=from:subject:message-id;
 bh=8KdUPN/kDHrCyQAEtqrs7AtoZ3cY9msJDRKqntTlam8=;
 b=kWda/v8OnBMOLLLvV/UOH+TiBFvAm3dtBXCIugwn+mSGo/Er5BpYrp+HMYz8YlRSvzXKFw2ef
 YirZYsmU9sUBCE1yAgqwkjuAS+Gy+NTdMXv0ovJhQZoytGPxxQ9c6lq
X-Developer-Key: i=junyi.zhao@amlogic.com; a=ed25519;
 pk=hiL5PjGIksGFiWvEx9J3MhQqU/ro6vNbj72NIw4bbvA=
X-Endpoint-Received: by B4 Relay for junyi.zhao@amlogic.com/20260924 with auth_id=1054
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The clocks are enabled by clk_bulk_prepare_enable() in probe() and are
only released by the runtime PM suspend callback. However, the runtime
PM callbacks may never have run before the driver is removed, e.g. when
CONFIG_PM is disabled or runtime PM is forbidden via sysfs, leaving the
clocks prepared and enabled after the driver is gone.

Check the runtime PM status in the remove path: if the device is still
active, disable and unprepare the clocks.

Fixes: 05be23ef78f7 ("i3c: master: svc: add runtime pm support")
Signed-off-by: Junyi Zhao <junyi.zhao@amlogic.com>
---
 drivers/i3c/master/svc-i3c-master.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/i3c/master/svc-i3c-master.c b/drivers/i3c/master/svc-i3c-master.c
index 365969fbbd92..5994e5a43015 100644
--- a/drivers/i3c/master/svc-i3c-master.c
+++ b/drivers/i3c/master/svc-i3c-master.c
@@ -2167,6 +2167,13 @@ static void svc_i3c_master_remove(struct platform_device *pdev)
 	i3c_master_unregister(&master->base);
 
 	pm_runtime_disable(&pdev->dev);
+	/*
+	 * Runtime suspend may never have run before remove (e.g. CONFIG_PM
+	 * disabled or runtime PM forbidden via sysfs), so balance the
+	 * clk_bulk_prepare_enable() from probe here.
+	 */
+	if (!pm_runtime_status_suspended(&pdev->dev))
+		clk_bulk_disable_unprepare(master->num_clks, master->clks);
 }
 
 static void svc_i3c_save_regs(struct svc_i3c_master *master)

---
base-commit: 7e0cef0dcbe0c561f09e8bbb950617ac36fb7dcb
change-id: 20261207-i3c-bug-fix-9c4c2d4baf8c

Best regards,
--  
Junyi Zhao <junyi.zhao@amlogic.com>

