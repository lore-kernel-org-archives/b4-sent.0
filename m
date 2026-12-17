From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 16 Dec 2026 18:54:42 -0600
Subject: [PATCH] ASoC: tas5720: Set the SSZ_DS bit for 88.2 and 96 kHz
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2648-v1-1-d7a15859801c@illinois.edu>
X-B4-Tracking: v=1; b=H4sIANIyI2sC/yXMQQ5AMBBA0avIrDUxE2lwFbFAB4MgrYpE3F2xf
 Iv/L3BshR0U0QWWD3GyLgEYR9AO9dKzEhMMlJBGQq2mxvdqJp1mKu8I0SQmz4yGEGyWOzm/WVn
 9dr4Zud3fA9z3A3GnHgFuAAAA
X-Change-ID: 20261216-kbug-l2648-9f211d0d98d6
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>
Cc: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 linux-sound@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797468884; l=1576;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=bNaCfJy3q2ePofwlOaICoyx9tJkW5UiGXjPi7cRJYHw=;
 b=v3zNEpTEa95M0I7ReVgJw6ZguN055i2eqk7lf3penym5o2h5qcgmU/X51wzosztxbJkjSVwCX
 UcvBCbf3wy2CtSA2tW0JWp1VT8R7pCFvG/0RC5RTkod4Dnh+ECmxtHw
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tas5720_hw_params() passes the bool ssz_ds as the value for the
TAS5720_SSZ_DS mask, which is BIT(3). The value is masked to zero, so
the bit is cleared for every rate and the amplifier is left in
single-speed mode for 88.2 and 96 kHz streams. Pass the mask as the
value when double speed is wanted.

Found by a static analysis tool.

Fixes: bd023ada36a6 ("ASoC: add support for TAS5720 digital amplifier")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  sound/soc/codecs/tas5720.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 sound/soc/codecs/tas5720.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/tas5720.c b/sound/soc/codecs/tas5720.c
index e4528b9a4494..9043be0a658a 100644
--- a/sound/soc/codecs/tas5720.c
+++ b/sound/soc/codecs/tas5720.c
@@ -73,7 +73,7 @@ static int tas5720_hw_params(struct snd_pcm_substream *substream,
 	}
 
 	ret = snd_soc_component_update_bits(component, TAS5720_DIGITAL_CTRL1_REG,
-				  TAS5720_SSZ_DS, ssz_ds);
+				  TAS5720_SSZ_DS, ssz_ds ? TAS5720_SSZ_DS : 0);
 	if (ret < 0) {
 		dev_err(component->dev, "error setting sample rate: %d\n", ret);
 		return ret;

---
base-commit: 13ad872349939d516e1ffd3d7d81ff7fb6b9b91e
change-id: 20261216-kbug-l2648-9f211d0d98d6

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

