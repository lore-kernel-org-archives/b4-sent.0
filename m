From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:29:26 +0400
Subject: [PATCH v2] ASoC: wm8994: free only the mic detect IRQ that was
 requested
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-v07-v2-1-80d13362a61b@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNyw6CMBBFf4XM2hKmpDxc8R+GRR+DjIlAWmhUw
 r8LuHR5knPPXSGQZwpwTVbwFDnwOOwgLwnYXg93Eux2BpnJAlHWIshJxKwUZaVQqc7IXDnY7cl
 Tx6+zdGt/HBbzIDsf88PoOcyjf59XEQ/vvxpRoCCX1xaNqwpHzdN8Fs2ptqkmaLdt+wLhB+pYs
 wAAAA==
X-Change-ID: 20261129-s2p-v07-785155fb235d
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077767; l=4461;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=k5Nnfkcu1F4iHoTZJxpIeJeeJ0pVWVrwttx3/qLKUEI=;
 b=He1GQssic9DEtFp3wTi4foAM+LitiohjMWfM4eyNk2vIt8DMGxI+NGS4fzjkqd60sZG2cHuNo
 DnorBGcsCW3CfCucL3zmOJkRb2gQxBuoQq8tKuz7WEGrZ0MhErorne7
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wm8994_component_probe() requests either the platform mic detect
interrupt or the internal MIC1_DET one. When the platform request
fails, it only warns and keeps micdet_irq set, so the probe error path
and remove() call free_irq() on an interrupt this driver never got.
remove() on WM8994 also frees the internal MIC1_DET interrupt when the
platform one is in use, and on WM8958 and WM1811 it never frees the
internal one.

When the platform request fails, clear micdet_irq and fall back to the
internal interrupt. On the probe error path and in remove(), free the
platform interrupt if micdet_irq is set and the internal one otherwise.

Fixes: 9b7c525dfaa9 ("ASoC: Support WM8958 direct microphone detection IRQ")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by the spec2patch formal prover, with the help of an AI coding
assistant (Claude); I reviewed the analysis and the fix.
---
Changes in v2:
- Fall back to the internal MIC1_DET interrupt when the platform one
  cannot be requested, and free the internal one in remove() and on
  the probe error path only when it was requested (Mark).
- Drop the Reviewed-by from Charles, the patch changed.
- Link to v1: https://patch.msgid.link/20261129-s2p-v07-v1-1-ed39c1bd86de@mbzuai.ac.ae
---
 sound/soc/codecs/wm8994.c | 41 +++++++++++++++++++++++++++++------------
 1 file changed, 29 insertions(+), 12 deletions(-)

diff --git a/sound/soc/codecs/wm8994.c b/sound/soc/codecs/wm8994.c
index 59a5e7f9d4b8..6090b5458a1c 100644
--- a/sound/soc/codecs/wm8994.c
+++ b/sound/soc/codecs/wm8994.c
@@ -4280,23 +4280,31 @@ static int wm8994_component_probe(struct snd_soc_component *component)
 
 	switch (control->type) {
 	case WM8994:
-		if (wm8994->micdet_irq)
+		if (wm8994->micdet_irq) {
 			ret = request_threaded_irq(wm8994->micdet_irq, NULL,
 						   wm8994_mic_irq,
 						   IRQF_TRIGGER_RISING |
 						   IRQF_ONESHOT,
 						   "Mic1 detect",
 						   wm8994);
-		 else
+			if (ret != 0) {
+				dev_warn(component->dev,
+					 "Failed to request Mic1 detect IRQ: %d\n",
+					 ret);
+				wm8994->micdet_irq = 0;
+			}
+		}
+
+		if (!wm8994->micdet_irq) {
 			ret = wm8994_request_irq(wm8994->wm8994,
 					WM8994_IRQ_MIC1_DET,
 					wm8994_mic_irq, "Mic 1 detect",
 					wm8994);
-
-		if (ret != 0)
-			dev_warn(component->dev,
-				 "Failed to request Mic1 detect IRQ: %d\n",
-				 ret);
+			if (ret != 0)
+				dev_warn(component->dev,
+					 "Failed to request Mic1 detect IRQ: %d\n",
+					 ret);
+		}
 
 
 		ret = wm8994_request_irq(wm8994->wm8994,
@@ -4336,15 +4344,18 @@ static int wm8994_component_probe(struct snd_soc_component *component)
 						   IRQF_ONESHOT,
 						   "Mic detect",
 						   wm8994);
-			if (ret != 0)
+			if (ret != 0) {
 				dev_warn(component->dev,
 					 "Failed to request Mic detect IRQ: %d\n",
 					 ret);
-		} else {
+				wm8994->micdet_irq = 0;
+			}
+		}
+
+		if (!wm8994->micdet_irq)
 			wm8994_request_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
 					   wm8958_mic_irq, "Mic detect",
 					   wm8994);
-		}
 	}
 
 	switch (control->type) {
@@ -4587,6 +4598,8 @@ err_irq:
 	wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_SHRT, wm8994);
 	if (wm8994->micdet_irq)
 		free_irq(wm8994->micdet_irq, wm8994);
+	else
+		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET, wm8994);
 	for (i = 0; i < ARRAY_SIZE(wm8994->fll_locked); i++)
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_FLL1_LOCK + i,
 				&wm8994->fll_locked[i]);
@@ -4622,18 +4635,22 @@ static void wm8994_component_remove(struct snd_soc_component *component)
 	case WM8994:
 		if (wm8994->micdet_irq)
 			free_irq(wm8994->micdet_irq, wm8994);
+		else
+			wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
+					wm8994);
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC2_DET,
 				wm8994);
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_SHRT,
 				wm8994);
-		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
-				wm8994);
 		break;
 
 	case WM1811:
 	case WM8958:
 		if (wm8994->micdet_irq)
 			free_irq(wm8994->micdet_irq, wm8994);
+		else
+			wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
+					wm8994);
 		break;
 	}
 	release_firmware(wm8994->mbc);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-v07-785155fb235d

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

