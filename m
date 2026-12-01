From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:25:23 +0400
Subject: [PATCH v3 2/2] ASoC: wm8994: free the Mic 2 short IRQ on component
 remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-v07-v3-2-c6f80695b6dc@mbzuai.ac.ae>
References: <20261201-s2p-v07-v3-0-c6f80695b6dc@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-v07-v3-0-c6f80695b6dc@mbzuai.ac.ae>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Charles Keepax <ckeepax@opensource.cirrus.com>, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153125; l=1190;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=0WI+OEcOTVd8gZEBnjB4Vczain+1yip1LIbRqSUNWcQ=;
 b=9MJP5h2xc3fPLD4j+4RAN04JtFfAZ7BmjILkiNquA67EwQTp+BA21WJueG23GioHmw0JG8FSH
 0ULIzGqicgcAzuA8tDM8TeDd022V1/IAhiL2DyRHX73bYO2PUVvhiBy
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On WM8994, wm8994_component_probe() requests the MIC2_SHRT interrupt,
but wm8994_component_remove() does not free it. The handler stays
registered with the driver data as its cookie. A later probe of the
component cannot request the interrupt again, and if the codec driver
is unbound the handler can run with freed driver data.

Free it in remove() like the other microphone interrupts.

Fixes: 9b7c525dfaa9 ("ASoC: Support WM8958 direct microphone detection IRQ")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/wm8994.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/soc/codecs/wm8994.c b/sound/soc/codecs/wm8994.c
index 20b78dc56fca..6fc42ceeace3 100644
--- a/sound/soc/codecs/wm8994.c
+++ b/sound/soc/codecs/wm8994.c
@@ -4654,6 +4654,8 @@ static void wm8994_component_remove(struct snd_soc_component *component)
 		else
 			wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_DET,
 					wm8994);
+		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC2_SHRT,
+				wm8994);
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC2_DET,
 				wm8994);
 		wm8994_free_irq(wm8994->wm8994, WM8994_IRQ_MIC1_SHRT,

-- 
Git-157)

