From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 22:30:47 -0300
Subject: [PATCH] mfd: madera: Assert reset when requesting the reset GPIO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-madera-reset-request-v1-1-fcad9aca3996@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMBCE4VcpezbQJKQFX0U8pMlot2DV3bQUS
 t/dqJeB7zD/TgphKJ2bnQQrKz/nCntqKI1xvsNwribXus661ptHzJBoBIpS971Ai8mdRfB9CqH
 3VK8vwY23X/Zy/VuXYUIq3xYdxwc//JjbeAAAAA==
X-Change-ID: 20261203-madera-reset-request-d61e537c5573
To: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, Lee Jones <lee@kernel.org>
Cc: Nikesh Oswal <Nikesh.Oswal@cirrus.com>, linux-sound@vger.kernel.org, 
 patches@opensource.cirrus.com, mfd@lists.linux.dev, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796347847; l=1970;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=MeQDgS+z0+EkwxbWWmYHjoj+a4Ff93JkDnpmPo/Yxpc=;
 b=I0+Q8XEoGx8m+lhkmlKRTCS3t98ai3F4d9uiK/2xH41sMdeCZdnbxU1hgAkCDEXbvkV4PLuqV
 e0Cc8ETJc3FBdVXiUIQTlWaGKuPVVeiShtZwSjwdByZu8J0pufUY0NU
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The reset GPIO is set by raw value, low asserting reset, and the probe
releases it after turning on the chip's core supplies. It is requested
as GPIOD_OUT_LOW, a logical value, though, which drives it high when the
device tree flags it GPIO_ACTIVE_LOW, so the chip is powered up with its
reset released.

Request the GPIO as is, then make it an output driving the line low
whatever its polarity.

Fixes: 16b27467f46c ("mfd: madera: Add common support for Cirrus Logic Madera codecs")
Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
Tested on a CS47L35, the Motorola Moto X4, with the GPIO flagged
GPIO_ACTIVE_LOW and 0.
---
 drivers/mfd/madera-core.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/mfd/madera-core.c b/drivers/mfd/madera-core.c
index 2f74a8c644a3..461136e1425a 100644
--- a/drivers/mfd/madera-core.c
+++ b/drivers/mfd/madera-core.c
@@ -389,15 +389,24 @@ EXPORT_SYMBOL_GPL(madera_of_match);
 static int madera_get_reset_gpio(struct madera *madera)
 {
 	struct gpio_desc *reset;
+	int ret;
 
 	if (madera->pdata.reset)
 		return 0;
 
-	reset = devm_gpiod_get_optional(madera->dev, "reset", GPIOD_OUT_LOW);
+	reset = devm_gpiod_get_optional(madera->dev, "reset", GPIOD_ASIS);
 	if (IS_ERR(reset))
 		return dev_err_probe(madera->dev, PTR_ERR(reset),
 				"Failed to request /RESET");
 
+	/* Assert reset, driving the line low whatever its polarity */
+	if (reset) {
+		ret = gpiod_direction_output(reset, gpiod_is_active_low(reset));
+		if (ret)
+			return dev_err_probe(madera->dev, ret,
+					     "Failed to assert /RESET\n");
+	}
+
 	/*
 	 * A hard reset is needed for full reset of the chip. We allow running
 	 * without hard reset only because it can be useful for early

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-madera-reset-request-d61e537c5573

Best regards,
--  
Fabricio Akio <fabricioakio@gmail.com>

