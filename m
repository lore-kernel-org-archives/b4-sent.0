From: Suyuan Wang <shyckless@gmail.com>
Date: Tue, 15 Dec 2026 19:53:57 +0000
Subject: [PATCH] media: i2c: ov7251: Power off the sensor if subdev
 registration fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-ov7251-v1-1-f050dad09f20@gmail.com>
X-B4-Tracking: v=1; b=H4sIANWaIWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NT3fwycyNTQ91U45SkFGOT1MREszQloOKCotS0zAqwQdGxEH5xaVJ
 WanIJSLdSbS0ANfJ4KGoAAAA=
X-Change-ID: 20261215-ov7251-e3dbd34eaa6f
To: sakari.ailus@linux.intel.com, mchehab@kernel.org
Cc: djrscally@gmail.com, antoine.pichot@gmail.com, 
 linux-kernel@vger.kernel.org, andriy.shevchenko@linux.intel.com, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797364437; l=2223;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=EQL0tWknfag+PvOS80N2Pa30ZCG0zRAPC28VT2weGHY=;
 b=UCPEyM1aTjcUsU3cHqvgj29m7/0x3QY1hFkMB57kaSq4aZhsk58bA/iJbVte0JvWh/lvcprMc
 rKta9iTQ5dnD7qFrFawPyQoSO9HIeLsPo1HtfXnk4kUoj2FwNkWCra/
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

ov7251_probe() drops its runtime PM reference before it registers the
async subdev, and the registration error path skips the runtime PM and
power cleanup:

	pm_runtime_put_autosuspend(&client->dev);

	ret = v4l2_async_register_subdev(&ov7251->sd);
	if (ret < 0) {
		dev_err(dev, "could not register v4l2 device\n");
		goto free_entity;
	}

Runtime PM is left enabled and the sensor is not powered off. If
autosuspend has not run before the failed probe is cleaned up, the
sensor is left powered on, with the regulators and the clock that
ov7251_set_power_on() enabled still on.

Keep the runtime PM reference until the subdev is registered, and use
the existing err_pm_runtime label on failure. It disables runtime PM,
drops the reference and powers the sensor off.

Found with a static analysis tool and checked by hand.

Fixes: 207f4162f1c9 ("media: i2c: Add pm_runtime support to ov7251")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
This touches the same error labels in ov7251_probe() as patch 5/9 of
Antoine Pichot's v3 series, so the two conflict textually. The fixes do
not overlap, and I can rebase on top of that series if it goes in first:
https://lore.kernel.org/all/20261113024059.1087031-1-antoine.pichot@gmail.com/

Compile tested on x86_64 (W=1). I don't have the hardware.
---
 drivers/media/i2c/ov7251.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/ov7251.c b/drivers/media/i2c/ov7251.c
index 9b9bc1226e88..6e19438bac0f 100644
--- a/drivers/media/i2c/ov7251.c
+++ b/drivers/media/i2c/ov7251.c
@@ -1748,14 +1748,15 @@ static int ov7251_probe(struct i2c_client *client)
 
 	pm_runtime_set_autosuspend_delay(&client->dev, 1000);
 	pm_runtime_use_autosuspend(&client->dev);
-	pm_runtime_put_autosuspend(&client->dev);
 
 	ret = v4l2_async_register_subdev(&ov7251->sd);
 	if (ret < 0) {
 		dev_err(dev, "could not register v4l2 device\n");
-		goto free_entity;
+		goto err_pm_runtime;
 	}
 
+	pm_runtime_put_autosuspend(&client->dev);
+
 	ov7251_init_state(&ov7251->sd, NULL);
 
 	return 0;



