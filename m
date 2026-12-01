From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:22:51 +0400
Subject: [PATCH 1/3] ASoC: codecs: es8323: Remove mclk calls from
 es8323_set_bias_level
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-es-v1-1-a628a12e89ad@mbzuai.ac.ae>
References: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-es-v1-0-a628a12e89ad@mbzuai.ac.ae>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Binbin Zhou <zhoubinbin@loongson.cn>, Zhang Yi <zhangyi@everest-semi.com>, 
 David Yang <yangxiaohua@everest-semi.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152973; l=2504;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=xRrAuXpaNd2WZHin357ibHcA7rSRlTx6Cwc6hgrdv6g=;
 b=H7346Q66jZq0OQMY8zmFp9+p6EGWW+CDDjEogyhNQqVj8yxF+QAJAlYnz7dL3UQU3Yx4VMnT7
 C1c+6LUuTa7Am246Pva2+kF5tEFUES4/F5c306PS4e7bQybRtEPJCuE
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

es8323_probe() enables mclk and es8323_remove() disables it, so the
clock is on for as long as the component is bound to a card.
es8323_set_bias_level() also enables it for SND_SOC_BIAS_PREPARE and
disables it for SND_SOC_BIAS_OFF, and these calls do not balance.

DAPM passes through PREPARE on the way to ON and again on the way back,
so each cycle from OFF to ON and back to OFF enables the clock twice
and disables it once. es8323_remove() calls es8323_set_bias_level()
with SND_SOC_BIAS_OFF after its own clk_disable_unprepare(), which
disables the clock a second time. If the card is unbound before any
stream was played, that disable has no matching enable and the clk core
can warn "already disabled" and "already unprepared". After two or more
such cycles the clock stays enabled when the card is unbound.

Remove the clock calls from es8323_set_bias_level() and keep the pair
in es8323_probe() and es8323_remove(). The clock state while the card
is bound does not change, because the enable in es8323_probe() already
kept the clock on.

Fixes: b97391a604b9 ("ASoC: codecs: Add support for ES8323")
Fixes: 3c5ddd56aa93 ("ASoC: codecs: es8323: Enable proper DAPM widgets for chip power")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/es8323.c | 8 --------
 1 file changed, 8 deletions(-)

diff --git a/sound/soc/codecs/es8323.c b/sound/soc/codecs/es8323.c
index 4cd9ddc48412..022d5c2cef57 100644
--- a/sound/soc/codecs/es8323.c
+++ b/sound/soc/codecs/es8323.c
@@ -686,17 +686,10 @@ static int es8323_probe(struct snd_soc_component *component)
 static int es8323_set_bias_level(struct snd_soc_component *component,
 				 enum snd_soc_bias_level level)
 {
-	struct es8323_priv *es8323 = snd_soc_component_get_drvdata(component);
-	int ret;
-
 	switch (level) {
 	case SND_SOC_BIAS_ON:
 		break;
 	case SND_SOC_BIAS_PREPARE:
-		ret = clk_prepare_enable(es8323->mclk);
-		if (ret)
-			return ret;
-
 		snd_soc_component_write(component, ES8323_CHIPLOPOW1, 0x00);
 		snd_soc_component_write(component, ES8323_CHIPLOPOW2, 0x00);
 		snd_soc_component_update_bits(component, ES8323_ADCPOWER,
@@ -707,7 +700,6 @@ static int es8323_set_bias_level(struct snd_soc_component *component,
 	case SND_SOC_BIAS_OFF:
 		snd_soc_component_write(component, ES8323_CHIPLOPOW1, 0xff);
 		snd_soc_component_write(component, ES8323_CHIPLOPOW2, 0xff);
-		clk_disable_unprepare(es8323->mclk);
 		break;
 	}
 

-- 
Git-157)

