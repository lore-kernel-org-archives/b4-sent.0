From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:25:22 +0400
Subject: [PATCH v3 1/2] ASoC: wm8994: free only the mic detect IRQ that was
 requested
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-v07-v3-1-c6f80695b6dc@mbzuai.ac.ae>
References: <20261201-s2p-v07-v3-0-c6f80695b6dc@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-v07-v3-0-c6f80695b6dc@mbzuai.ac.ae>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153125; l=3829;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=3qV2Y7G23+CBLc++dFmxWMj/c2Aq8uODKyRj4QSmSzw=;
 b=On6DL6qMLEH41njMSs56a8AYf67GrUcMXDsRDKAOvIy+7rVTUt5UaXJM3roqhlFIqmCYyDfsr
 hIiZ5xDD4aFDSYhPwjTIvJcLXM+ZHSjg9+3IWWD9kXBD7mnuCr5t3Ox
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
 sound/soc/codecs/wm8994.c | 41 +++++++++++++++++++++++++++++------------
 1 file changed, 29 insertions(+), 12 deletions(-)

diff --git a/sound/soc/codecs/wm8994.c b/sound/soc/codecs/wm8994.c
index fcaeff208eb7..20b78dc56fca 100644
--- a/sound/soc/codecs/wm8994.c
+++ b/sound/soc/codecs/wm8994.c
@@ -4288,23 +4288,31 @@ static int wm8994_component_probe(struct snd_soc_component *component)
 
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
@@ -4344,15 +4352,18 @@ static int wm8994_component_probe(struct snd_soc_component *component)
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
@@ -4595,6 +4606,8 @@ err_irq:
 	wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_SHRT, wm8994);
 	if (wm8994->micdet_irq)
 		free_irq(wm8994->micdet_irq, wm8994);
+	else
+		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET, wm8994);
 	for (i = 0; i < ARRAY_SIZE(wm8994->fll_locked); i++)
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_FLL1_LOCK + i,
 				&wm8994->fll_locked[i]);
@@ -4638,18 +4651,22 @@ static void wm8994_component_remove(struct snd_soc_component *component)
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
 	if (control->type == WM8994 || control->type == WM1811)

-- 
Git-157)

