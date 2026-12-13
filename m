From: Suyuan Wang <shyckless@gmail.com>
Date: Sun, 13 Dec 2026 10:41:28 +0000
Subject: [PATCH] iio: light: apds9960: Disable runtime PM on probe failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-apds9960-v1-1-969115b7febf@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFd2HmsC/yXMQQ5AMBCF4avIrDXRCsJVxGK0g7FAOoikcXfF8
 kv+9wIIeSaBJgng6WThdYnQaQJ2wmUkxS4aTGZKbXSucHNS12WmEPPC2cFWDguI+eZp4Ou7arv
 fcvQz2f3dw30/2KBAbGwAAAA=
X-Change-ID: 20261213-apds9960-aa35dcfc7da5
To: jic23@kernel.org
Cc: sozdayvek@gmail.com, nuno.sa@analog.com, dlechner@baylibre.com, 
 linux-kernel@vger.kernel.org, andy@kernel.org, linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797158487; l=2608;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=YLUqz3GFcFWeBU2EPJpGF8TZJrqlLcQnoPaKggijH5A=;
 b=N83uBH4UMjW02cRjnRREgwDdPTq0G71B95OA/J6fvLtA1UNn4OfaM8qiXgKOe0QC+3lEepcsH
 2min1V43ZNWA3z/2veD8ixhoJXpic7HQ3IOWqMwh23KGk0mGHJhftIl
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

apds9960_probe() enables runtime PM and takes a usage reference in
apds9960_power_on(). If a later step fails, for example because there
is no valid IRQ, the error path only calls pm_runtime_put_autosuspend().
Runtime PM stays enabled for a device that has no driver.

If the probe is tried again, pm_runtime_set_active() returns -EAGAIN
because runtime PM is still enabled. The error path then drops a usage
reference that this probe never took:

  apds9960 0-0039: no valid irq defined
  apds9960 0-0039: probe with driver apds9960 failed with error -22
  apds9960 0-0039: Runtime PM usage count underflow!
  apds9960 0-0039: probe with driver apds9960 failed with error -11

Undo the runtime PM setup in the error path and power the chip off, as
apds9960_remove() does. Return directly if pm_runtime_set_active()
fails, because there is nothing to undo at that point.

Found with a static analysis tool and checked by hand.

Fixes: aff268cd532e ("iio: light: add APDS9960 ALS + promixity driver")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Tested in QEMU with i2c-stub and no IRQ, binding the driver three times.
Before the patch, the second and third probe fail with -11 as shown
above. With the patch, every probe fails with -22 and there is no
underflow message. I don't have the hardware.

Stepan Ionichev sent a devm version of this fix in May [1]. The review
asked not to mix devm with the goto cleanup, so this patch unwinds by
hand.

[1] https://lore.kernel.org/linux-iio/abf95e4e9a43c08ce429578ea067155ff5178d73.1780051096.git.sozdayvek@gmail.com/
---
 drivers/iio/light/apds9960.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/light/apds9960.c b/drivers/iio/light/apds9960.c
index f7d8b1b60eb2..c1edfa252e20 100644
--- a/drivers/iio/light/apds9960.c
+++ b/drivers/iio/light/apds9960.c
@@ -1088,7 +1088,7 @@ static int apds9960_probe(struct i2c_client *client)
 
 	ret = pm_runtime_set_active(&client->dev);
 	if (ret)
-		goto error_power_down;
+		return ret;
 
 	pm_runtime_enable(&client->dev);
 	pm_runtime_set_autosuspend_delay(&client->dev, 5000);
@@ -1126,7 +1126,10 @@ static int apds9960_probe(struct i2c_client *client)
 	return 0;
 
 error_power_down:
-	pm_runtime_put_autosuspend(&client->dev);
+	pm_runtime_disable(&client->dev);
+	pm_runtime_set_suspended(&client->dev);
+	pm_runtime_put_noidle(&client->dev);
+	apds9960_set_powermode(data, 0);
 
 	return ret;
 }



