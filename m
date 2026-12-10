From: "Alex A. Mihaylov" <minimumlaw@rambler.ru>
Date: Thu, 10 Dec 2026 14:39:35 +0300
Subject: [PATCH] ASoC: sgtl5000: Retry reading CHIP_ID after enabling MCLK
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sgtl5000-mclk-v1-1-05b8c90822b5@rambler.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3eL0khxTAwMD3dzknGzdFNPUZANTAwujJMMkJaCegqLUtMwKsHn
 RsbW1AMnGUq5fAAAA
X-Change-ID: 20261210-sgtl5000-mclk-d5ec05082b1b
To: Fabio Estevam <festevam@gmail.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 "Alex A. Mihaylov" <minimumlaw@rambler.ru>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796902776; l=1333;
 i=minimumlaw@rambler.ru; s=20261210; h=from:subject:message-id;
 bh=ugcEtaKouG9EYbBNaVBJ61v13ADJJLH5ctd4gEV7eEY=;
 b=ig9T7Or8/1yCa3OguzF49Nj9RWoeW0MpRq/HAFR2fkGycZjDeYZe/4E/1aVs+kbwi/qPGrqkb
 PdAbeqqUWpkDbgwiR6yj6CVXU8Np+8bvyg+j2Ifg+DiT7bg2Av45cM1
X-Developer-Key: i=minimumlaw@rambler.ru; a=ed25519;
 pk=i0ApWt9Y9H+PQlEAgMFGcUuO62sOAccYMwNok0JTlhg=
X-Endpoint-Received: by B4 Relay for minimumlaw@rambler.ru/20261210 with auth_id=1824
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some clock generators and buffered MCLK lines require slightly more than
1 us after clk_prepare_enable() to deliver the 8 MCLK cycles needed
before I2C access. Retry reading SGTL5000_CHIP_ID with short delays
before failing probe.

Signed-off-by: Alex A. Mihaylov <minimumlaw@rambler.ru>
---
 sound/soc/codecs/sgtl5000.c | 11 ++++++-----
 1 file changed, 6 insertions(+), 5 deletions(-)

diff --git a/sound/soc/codecs/sgtl5000.c b/sound/soc/codecs/sgtl5000.c
index 35df1a8c4c8c..957d77bea616 100644
--- a/sound/soc/codecs/sgtl5000.c
+++ b/sound/soc/codecs/sgtl5000.c
@@ -1621,11 +1621,12 @@ static int sgtl5000_i2c_probe(struct i2c_client *client)
 		goto disable_regs;
 	}
 
-	/* Need 8 clocks before I2C accesses */
-	udelay(1);
-
-	/* read chip information */
-	ret = regmap_read(sgtl5000->regmap, SGTL5000_CHIP_ID, &reg);
+	/* Read chip information; allow extra MCLK cycles to stabilize */
+	value = 10;
+	do {
+		usleep_range(10, 20);
+		ret = regmap_read(sgtl5000->regmap, SGTL5000_CHIP_ID, &reg);
+	} while (ret && --value);
 	if (ret) {
 		dev_err(&client->dev, "Error reading chip id %d\n", ret);
 		goto disable_clk;

---
base-commit: ae2da5a6aa126316260cef770508cd74b287c0c3
change-id: 20261210-sgtl5000-mclk-d5ec05082b1b

Best regards,
-- 
Alex A. Mihaylov <minimumlaw@rambler.ru>

