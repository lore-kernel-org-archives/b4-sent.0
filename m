From: Lewis Lakerink <lewis@retsim.com>
Date: Fri, 01 Jan 2027 15:14:58 +1100
Subject: [PATCH 3/3] ASoC: codecs: rt5682s: Fix a NULL dereference if
 calibration fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-upstream-rt5682s-card-rebind-v1-3-795f0f015a4a@retsim.com>
References: <20270101-upstream-rt5682s-card-rebind-v1-0-795f0f015a4a@retsim.com>
In-Reply-To: <20270101-upstream-rt5682s-card-rebind-v1-0-795f0f015a4a@retsim.com>
To: Oder Chiou <oder_chiou@realtek.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Derek Fang <derek.fang@realtek.com>, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Lewis Lakerink <lewis@retsim.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798776907; l=1329;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=YBBGeHoEpG+OSCQsUJSiPRzc5d2phQBxENydM4U/dzU=;
 b=2mYKqTEzrX05nNqzhWlgq3GuEln7JNS9Vik+mr3op8Ymp65RO1UHRiaQC+sSDg/DNKCO5BO90
 5gKWk8XpXHVDIcTHp0iyguipCDWaGm4ho6e+WQx1DTWrohYXALQK3v+
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rt5682s_calibrate() runs in the i2c probe, before there's a component,
but it uses rt5682s->component->dev to print the error if the
calibration times out. Use the regmap's device instead.

I haven't seen the calibration fail by itself. To test this I used a
kretprobe to make HP_CALIB_ST_1 always read as busy. Without this patch
the probe crashes:

  Unable to handle kernel NULL pointer dereference at virtual address 0000000000000010
  pc : rt5682s_i2c_probe+0x474/0x91c [snd_soc_rt5682s]

With it the error is printed, and the card still binds.

Fixes: bdd229ab26be ("ASoC: rt5682s: Add driver for ALC5682I-VS codec")
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 sound/soc/codecs/rt5682s.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/rt5682s.c b/sound/soc/codecs/rt5682s.c
index ace7451030..7d668b370c 100644
--- a/sound/soc/codecs/rt5682s.c
+++ b/sound/soc/codecs/rt5682s.c
@@ -3054,7 +3054,7 @@ static void rt5682s_calibrate(struct rt5682s_priv *rt5682s)
 	}
 
 	if (count >= 60)
-		dev_err(rt5682s->component->dev, "HP Calibration Failure\n");
+		dev_err(regmap_get_device(rt5682s->regmap), "HP Calibration Failure\n");
 
 	/* restore settings */
 	regmap_write(rt5682s->regmap, RT5682S_MICBIAS_2, 0x0180);

-- 
2.53.0.697.g625c4fb2daa

