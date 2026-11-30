From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:57:10 +0400
Subject: [PATCH] ASoC: wm8993: Fix unbalanced regulator disables on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-d101-v1-1-84a6b2587e74@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWtiKi71KmKhNRgLpINIxLsrl
 l/yn3OBkGcSqKILPB0svMwBGEfgxnYeSHEXDDrROaI2SvSqOkxQmby0BTlrUswg5Kunns/vqm5
 +y24nctu7h/t+AG/0dcNsAAAA
X-Change-ID: 20261129-s2p-d101-968b7ecb9315
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Mark Brown <broonie@opensource.wolfsonmicro.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796079431; l=2350;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=9djRIuQ6ldcSeBf6TNd4Wn37SpyuytJk1R0sKhTFfIc=;
 b=/FORCWEP+9UDo0/GmUV1/T1LVguIaHd3osRGDH6ACG21yWtj5ZJNb3DUAciaTCDql57m4qnPb
 BIWFL8Vj7GJBdUxYD406i6FAuyK4eVhsBq9gsnTXkHTz4CnlWK4LaSo
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The supplies are enabled during probe only to identify and reset the
device, and disabled again before the component is registered. After
that they are owned by wm8993_set_bias_level(), which enables them on
the OFF to STANDBY transition and disables them again in OFF.

wm8993_i2c_remove() still calls regulator_bulk_disable() on top of
this. With no card bound the supplies are already off, so the regulator
core warns about unbalanced disables on every unbind. With a card bound
and the codec in STANDBY it cuts the supplies while the component is
still registered, and the later OFF transition, run when devres
unregisters the component, then warns. The error path after a failed
component registration disables them a second time in the same way.

Drop the disable from remove() and from that error path.

Fixes: bfea3abb804f ("ASoC: Move WM8993 resource acquisition and device reset to bus probe")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 sound/soc/codecs/wm8993.c | 8 +++-----
 1 file changed, 3 insertions(+), 5 deletions(-)

diff --git a/sound/soc/codecs/wm8993.c b/sound/soc/codecs/wm8993.c
index fbadbb33b607..f84736bb5d26 100644
--- a/sound/soc/codecs/wm8993.c
+++ b/sound/soc/codecs/wm8993.c
@@ -1729,14 +1729,13 @@ static int wm8993_i2c_probe(struct i2c_client *i2c)
 			&soc_component_dev_wm8993, &wm8993_dai, 1);
 	if (ret != 0) {
 		dev_err(&i2c->dev, "Failed to register CODEC: %d\n", ret);
-		goto err_irq;
+		if (i2c->irq)
+			free_irq(i2c->irq, wm8993);
+		return ret;
 	}
 
 	return 0;
 
-err_irq:
-	if (i2c->irq)
-		free_irq(i2c->irq, wm8993);
 err_enable:
 	regulator_bulk_disable(ARRAY_SIZE(wm8993->supplies), wm8993->supplies);
 	return ret;
@@ -1748,7 +1747,6 @@ static void wm8993_i2c_remove(struct i2c_client *i2c)
 
 	if (i2c->irq)
 		free_irq(i2c->irq, wm8993);
-	regulator_bulk_disable(ARRAY_SIZE(wm8993->supplies), wm8993->supplies);
 }
 
 static const struct i2c_device_id wm8993_i2c_id[] = {

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-d101-968b7ecb9315

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

