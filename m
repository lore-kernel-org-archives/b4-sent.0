From: Muzaffer Kadir <muzafferkadir@mainlining.org>
Date: Sat, 19 Dec 2026 19:52:34 +0300
Subject: [PATCH v3 1/2] media: i2c: imx258: Add wait after enabling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-imx258-add-reset-gpio-patch-v3-1-73b646022b18@mainlining.org>
References: <20261219-imx258-add-reset-gpio-patch-v3-0-73b646022b18@mainlining.org>
In-Reply-To: <20261219-imx258-add-reset-gpio-patch-v3-0-73b646022b18@mainlining.org>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Ondrej Jirman <megi@xff.cz>, linux-media@vger.kernel.org, 
 phone-devel@vger.kernel.org, Muzaffer Kadir <muzafferkadir@mainlining.org>, 
 Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797699208; l=834;
 i=muzafferkadir@mainlining.org; s=20260816; h=from:subject:message-id;
 bh=9BdcLADNzn5UE4Axf9Us26Q2q7BmAvUUhQX+zRqHyKQ=;
 b=4h8turrJuPtL6nlcsIswhz/FbcTFIzij2Xcx+Nt/87pJ3iRWcAemwrU1HCp+BbiI8v+Jji7oH
 ER3Ulc35KlNBd6XD6a45Gg+25AG94oXyAVUEmLU1QYuZ9VliFtn2mrw
X-Developer-Key: i=muzafferkadir@mainlining.org; a=ed25519;
 pk=4zkv4suQ3cYcO4Z7CrV8JSSjEGLBGepUtvQCFjgnYIU=
X-Endpoint-Received: by B4 Relay for muzafferkadir@mainlining.org/20260816 with auth_id=954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After enabling the sensor, a 0.4 millisecond delay is required before
the sensor is ready for CCI access.

Link: https://lore.kernel.org/all/apF5oxsCf7MJt1lk@kekkonen.localdomain/T/#md6a0411e81a2e3a563c935348f2fb4f3d52df64f
Tested-by: Rudraksha Gupta <guptarud@gmail.com>
Signed-off-by: Muzaffer Kadir <muzafferkadir@mainlining.org>
---
 drivers/media/i2c/imx258.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/media/i2c/imx258.c b/drivers/media/i2c/imx258.c
index 14a8089653b6..81b1e14320e7 100644
--- a/drivers/media/i2c/imx258.c
+++ b/drivers/media/i2c/imx258.c
@@ -1131,6 +1131,7 @@ static int imx258_power_on(struct device *dev)
 		dev_err(dev, "failed to enable clock\n");
 		regulator_bulk_disable(IMX258_NUM_SUPPLIES, imx258->supplies);
 	}
+	fsleep(400);
 
 	return ret;
 }

-- 
2.56.1

