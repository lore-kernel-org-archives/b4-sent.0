From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:26:43 +0400
Subject: [PATCH] media: i2c: ov5648: Fix runtime PM leak when s_stream
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c23-v1-1-efebd0e28e01@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRaZC6ilhUDcYC6SAScXfF8
 kv+9y4QCkwCVXJBoIOFlzlCpwn40c0DKe6iATMstEarBFfl0SjEztnc2NL0BLFeA/V8fk9181v
 2diK/vXO47wdjBXM3awAAAA==
X-Change-ID: 20261129-s2p-c23-22da953973fe
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Paul Kocialkowski <paul.kocialkowski@bootlin.com>
Cc: Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 linux-media@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937204; l=1421;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Lc2QEpqtjnUmcudSdnR+5zGImX6sDLI5XiNKaQuYfhI=;
 b=6zNoWe+B2U0/QoivepzOxW4zCUai3dhPeow446ee7eVFs7KqydsvtzPhwawKRAG0K/KnaCBVH
 3alOhdnauvLCr6PxxujEEjh6hdpScz91VbRuuaNiT41kYyytoIjiU8q
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ov5648_s_stream() returns when ov5648_sw_standby() fails without
dropping the runtime PM reference. When enabling, the reference taken
at the start of the function is leaked. When disabling, the reference
held by the stream is never dropped.

Drop the reference on both paths.

Fixes: e43ccb0a045f ("media: i2c: Add support for the OV5648 image sensor")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 drivers/media/i2c/ov5648.c | 7 ++-----
 1 file changed, 2 insertions(+), 5 deletions(-)

diff --git a/drivers/media/i2c/ov5648.c b/drivers/media/i2c/ov5648.c
index bb06e66d28e0..6b27ca35a6a6 100644
--- a/drivers/media/i2c/ov5648.c
+++ b/drivers/media/i2c/ov5648.c
@@ -2149,13 +2149,10 @@ static int ov5648_s_stream(struct v4l2_subdev *subdev, int enable)
 		state->streaming = !!enable;
 	mutex_unlock(&sensor->mutex);
 
-	if (ret)
-		return ret;
-
-	if (!enable)
+	if (!enable || ret)
 		pm_runtime_put(sensor->dev);
 
-	return 0;
+	return ret;
 }
 
 static const struct v4l2_subdev_video_ops ov5648_subdev_video_ops = {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c23-22da953973fe

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

