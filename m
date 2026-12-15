From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 15 Dec 2026 17:53:22 -0600
Subject: [PATCH 3/3] ASoC: rt5668: Use the I2S1 data length value for 8-bit
 on AIF1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2500-v1-3-462996521f68@illinois.edu>
References: <20261215-kbug-l2500-v1-0-462996521f68@illinois.edu>
In-Reply-To: <20261215-kbug-l2500-v1-0-462996521f68@illinois.edu>
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>
Cc: Oder Chiou <oder_chiou@realtek.com>, 
 Derek Fang <derek.fang@realtek.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, linux-sound@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797378799; l=952;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=HJlbZyXhcwLEEXftA/+4LHgyG2O0sc7kdb4P0l8ESkQ=;
 b=L/2/QihbO5KUCUGOWugxv+5w6+Mu/N0IBnjn3PkpTOA+P8hi/gA7vtn7BiUAxtiZFg/te7dHS
 dl1UcLK+5a7DvgxstqWIKcHIwUB/tXVxnqzQMRS+TpA07eR3mCMjNND
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rt5668_hw_params() sets the I2S1 data length field for 8-bit samples
with RT5668_I2S2_DL_8, which is 0x3 and means 32-bit in that field.
An S8 stream on AIF1 is therefore configured with a 32-bit data
length. Use RT5668_I2S1_DL_8, as the other widths do.

Found by a static analysis tool.

Fixes: d59fb2856223 ("ASoC: rt5668: add rt5668B codec driver")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 sound/soc/codecs/rt5668.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/rt5668.c b/sound/soc/codecs/rt5668.c
index 834f83ad5f72..b35cd8a2cbeb 100644
--- a/sound/soc/codecs/rt5668.c
+++ b/sound/soc/codecs/rt5668.c
@@ -1908,7 +1908,7 @@ static int rt5668_hw_params(struct snd_pcm_substream *substream,
 		len_2 |= RT5668_I2S2_DL_24;
 		break;
 	case 8:
-		len_1 |= RT5668_I2S2_DL_8;
+		len_1 |= RT5668_I2S1_DL_8;
 		len_2 |= RT5668_I2S2_DL_8;
 		break;
 	default:

-- 
2.56.1

