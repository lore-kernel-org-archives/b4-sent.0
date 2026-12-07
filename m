From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 16:06:05 +0000
Subject: [PATCH] media: i2c: ov5647: Disable runtime PM if subdev
 registration fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-ov5647-v1-1-47c1ebb5cab8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGzZFmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNz3fwyUzMTc10DQ6O0NEvD1JRkkxQloOKCotS0zAqwQdGxEH5xaVJ
 WanIJSLdSbS0A98KStWoAAAA=
X-Change-ID: 20261207-ov5647-012ff91edc4d
To: sakari.ailus@linux.intel.com, mchehab@kernel.org, 
 dave.stevenson@raspberrypi.com, jacopo@jmondi.org
Cc: linux-kernel@vger.kernel.org, linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796659565; l=1672;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=kmdkD82N87y+TWF2hGzD/Oruzz42rL+eHAseBQD/yOA=;
 b=GyNWutA695uni9NdJoV11DlDTeWdNhGRmNbfqiSCqf77l8qk/7OCl6+oKIBbu8fuxT2pVoFau
 0TkDK4lEknYC8HYSxrXUvdzmNshQKdRlSP9j+B1LWW5yQx8TP8+cAXT
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

ov5647_probe() enables runtime PM before it registers the async subdev:

	pm_runtime_set_active(dev);
	pm_runtime_enable(dev);

	ret = v4l2_async_register_subdev_sensor(sd);
	if (ret < 0)
		goto v4l2_subdev_cleanup;

The error path powers the sensor off, but it never calls
pm_runtime_disable(). Runtime PM stays enabled after the failed probe,
so a subsequent probe attempt can hit an unbalanced pm_runtime_enable().

Disable runtime PM and mark the device suspended on this error path.

Found with a static analysis tool and checked by hand.

Fixes: ebcb6cafd10f ("media: i2c: ov5647: Switch to using the sub-device state lock")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1). I don't have the hardware.
---
 drivers/media/i2c/ov5647.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/ov5647.c b/drivers/media/i2c/ov5647.c
index b9d69ee50a0e..1a8946009c38 100644
--- a/drivers/media/i2c/ov5647.c
+++ b/drivers/media/i2c/ov5647.c
@@ -1242,7 +1242,7 @@ static int ov5647_probe(struct i2c_client *client)
 
 	ret = v4l2_async_register_subdev_sensor(sd);
 	if (ret < 0)
-		goto v4l2_subdev_cleanup;
+		goto pm_runtime_cleanup;
 
 	pm_runtime_idle(dev);
 
@@ -1250,7 +1250,9 @@ static int ov5647_probe(struct i2c_client *client)
 
 	return 0;
 
-v4l2_subdev_cleanup:
+pm_runtime_cleanup:
+	pm_runtime_disable(dev);
+	pm_runtime_set_suspended(dev);
 	v4l2_subdev_cleanup(sd);
 power_off:
 	ov5647_power_off(dev);



