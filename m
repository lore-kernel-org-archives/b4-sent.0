From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:29:15 +0400
Subject: [PATCH] ASoC: max98363: disable runtime PM on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-v06-v1-1-883ca2ec3c43@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqAMAxF0a1IxhaaogXdijjwk2ocqDRahOLer
 To8cN+LIOSZBOosgqfAwtuagHkGw9ytEykek8FoYxFNpcTsKmiryOFY6E47pBJSvXtyfH1PTft
 bzn6h4XjncN8PV+ULMGsAAAA=
X-Change-ID: 20261129-s2p-v06-ef1d40a0f1e5
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Ryan Lee <ryans.lee@analog.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937356; l=1611;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ZZF0+9hpHxJcCEjGX+iQ9xAdT2fwoTJASKwKIdyCtqQ=;
 b=Gc2sfSVA1mTzm1T3jT5gQRv5D75ONsC//jh1kQzHYo0MSeGw0yxzRNygycOSXfSkF9qwIzuQi
 qWuAUOW/6jxDPpR+U4pFElowyDlcW28rjpuh1ckKikBK888jIJPIgQ9
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

max98363_init() enables runtime PM for the SoundWire device, but the
driver has no remove callback, so runtime PM stays enabled after the
driver is unbound and the next bind warns about an unbalanced
pm_runtime_enable().

Add a remove callback that disables runtime PM, as the other Maxim and
Realtek SoundWire codecs do.

Fixes: 18c0af945fa3 ("ASoC: max98363: add soundwire amplifier driver")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
 sound/soc/codecs/max98363.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/sound/soc/codecs/max98363.c b/sound/soc/codecs/max98363.c
index 87755234a865..e93c49b2dd52 100644
--- a/sound/soc/codecs/max98363.c
+++ b/sound/soc/codecs/max98363.c
@@ -437,6 +437,11 @@ static int max98363_sdw_probe(struct sdw_slave *slave,
 	return max98363_init(slave, regmap);
 }
 
+static void max98363_sdw_remove(struct sdw_slave *slave)
+{
+	pm_runtime_disable(&slave->dev);
+}
+
 static const struct sdw_device_id max98363_id[] = {
 	SDW_SLAVE_ENTRY(0x019F, 0x8363, 0),
 	{},
@@ -449,6 +454,7 @@ static struct sdw_driver max98363_sdw_driver = {
 		.pm = pm_ptr(&max98363_pm),
 	},
 	.probe = max98363_sdw_probe,
+	.remove = max98363_sdw_remove,
 	.ops = &max98363_slave_ops,
 	.id_table = max98363_id,
 };

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v06-ef1d40a0f1e5

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

