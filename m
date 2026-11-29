From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:28:02 +0400
Subject: [PATCH] ASoC: wm8994: do not free the mic detect IRQ when its
 request failed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-v07-v1-1-ed39c1bd86de@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWuiI1W8ili4TBkLpINIxLsrl
 l/yn3OBkGcSKKMLPB0svMwBOo6gG5t5IMV9MGCCmdZYKMFVHYlVNjfaGNdianoI9erJ8fk9VfV
 v2duJuu2dw30/7E9HYGsAAAA=
X-Change-ID: 20261129-s2p-v07-785155fb235d
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Mark Brown <broonie@opensource.wolfsonmicro.com>, 
 Liam Girdwood <lrg@slimlogic.co.uk>, patches@opensource.cirrus.com, 
 linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937284; l=1916;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=v1Jrq6LoYTwsiI1YHZU04GyY+fkcccWpt1PWI0mK1LM=;
 b=MCrvY2cTWCGV+iFLdQbGZgZC75h2le1CMEYV5B/FCX8+Par9pkiA9VM3MK98e8YtWvixEEGId
 pZduDJ9ZCqkAaYZ6JB03dHu/LPhbcTadz4aXGppNeR8fGJgar5d0DU4
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When request_threaded_irq() for the platform mic detect interrupt
fails, wm8994_component_probe() only warns and keeps going with
micdet_irq still set. The probe error path and the component remove
then call free_irq() on an interrupt this driver never got, and the
IRQ core warns "Trying to free already-free IRQ".

Clear micdet_irq when the request fails.

Fixes: 9b7c525dfaa9 ("ASoC: Support WM8958 direct microphone detection IRQ")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
 sound/soc/codecs/wm8994.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/sound/soc/codecs/wm8994.c b/sound/soc/codecs/wm8994.c
index 59a5e7f9d4b8..a6426ef3ca17 100644
--- a/sound/soc/codecs/wm8994.c
+++ b/sound/soc/codecs/wm8994.c
@@ -4293,10 +4293,12 @@ static int wm8994_component_probe(struct snd_soc_component *component)
 					wm8994_mic_irq, "Mic 1 detect",
 					wm8994);
 
-		if (ret != 0)
+		if (ret != 0) {
 			dev_warn(component->dev,
 				 "Failed to request Mic1 detect IRQ: %d\n",
 				 ret);
+			wm8994->micdet_irq = 0;
+		}
 
 
 		ret = wm8994_request_irq(wm8994->wm8994,
@@ -4336,10 +4338,12 @@ static int wm8994_component_probe(struct snd_soc_component *component)
 						   IRQF_ONESHOT,
 						   "Mic detect",
 						   wm8994);
-			if (ret != 0)
+			if (ret != 0) {
 				dev_warn(component->dev,
 					 "Failed to request Mic detect IRQ: %d\n",
 					 ret);
+				wm8994->micdet_irq = 0;
+			}
 		} else {
 			wm8994_request_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
 					   wm8958_mic_irq, "Mic detect",

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v07-785155fb235d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

