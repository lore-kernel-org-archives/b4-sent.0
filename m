From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 15 Dec 2026 17:53:20 -0600
Subject: [PATCH 1/3] ASoC: rt5682s: Use the I2S1 data length value for
 8-bit on AIF1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2500-v1-1-462996521f68@illinois.edu>
References: <20261215-kbug-l2500-v1-0-462996521f68@illinois.edu>
In-Reply-To: <20261215-kbug-l2500-v1-0-462996521f68@illinois.edu>
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>
Cc: Oder Chiou <oder_chiou@realtek.com>, 
 Derek Fang <derek.fang@realtek.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, linux-sound@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797378799; l=974;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=hSE6gZd5MuPdl6B6r512yz8jZeVuM6X+jgBz9rgmVbw=;
 b=G89WJ58AhLplQ8hKoS2qkmiMffcgYtjOBRZKmZ50P8DmjKVIdmCfX8Eq9rzLwrfmxak/0H3y/
 WHkjX683zDXBquET00EZ2+y9SIWxasKEuJitjoZcgW8ob5g+ARINgs2
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rt5682s_hw_params() sets the I2S1 data length field for 8-bit samples
with RT5682S_I2S2_DL_8, which is 0x0 and means 16-bit in that field.
An S8 stream on AIF1 is therefore configured with a 16-bit data
length. Use RT5682S_I2S1_DL_8, as the other widths do.

Found by a static analysis tool.

Fixes: bdd229ab26be ("ASoC: rt5682s: Add driver for ALC5682I-VS codec")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 sound/soc/codecs/rt5682s.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/rt5682s.c b/sound/soc/codecs/rt5682s.c
index f72c5ea7225a..0319a25985c6 100644
--- a/sound/soc/codecs/rt5682s.c
+++ b/sound/soc/codecs/rt5682s.c
@@ -2089,7 +2089,7 @@ static int rt5682s_hw_params(struct snd_pcm_substream *substream,
 		len_2 |= RT5682S_I2S2_DL_24;
 		break;
 	case 8:
-		len_1 |= RT5682S_I2S2_DL_8;
+		len_1 |= RT5682S_I2S1_DL_8;
 		len_2 |= RT5682S_I2S2_DL_8;
 		break;
 	default:

-- 
2.56.1

