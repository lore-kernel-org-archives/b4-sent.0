From: Lewis Lakerink <lewis@retsim.com>
Date: Fri, 01 Jan 2027 15:14:57 +1100
Subject: [PATCH 2/3] ASoC: codecs: rt5682s: Don't reset the codec when the
 card goes away
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-upstream-rt5682s-card-rebind-v1-2-795f0f015a4a@retsim.com>
References: <20270101-upstream-rt5682s-card-rebind-v1-0-795f0f015a4a@retsim.com>
In-Reply-To: <20270101-upstream-rt5682s-card-rebind-v1-0-795f0f015a4a@retsim.com>
To: Oder Chiou <oder_chiou@realtek.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Derek Fang <derek.fang@realtek.com>, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Lewis Lakerink <lewis@retsim.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798776907; l=2082;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=Vo7QhxOytlryS2tE9FqRghwT/OjKK4PgZ821Z1knE6g=;
 b=c2kKfI/F2HaVRwmFoLyjWturPSW4j57Pu3Ma9c7w7AkhKg349fb2GvAxSZqifqdgH4w7rZ6Hn
 J+m+n2+VgkBDA3z/iKEYe36PSrL/x1ksFh+K9mzIuFwJU3ajgiKJWba
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rt5682s_remove() resets the codec, but the codec is only set up in the
i2c probe, and that doesn't run again when the next card binds. The
reset doesn't update the register cache either, so regmap_update_bits()
skips writes that match the cached value.

With the previous patch applied, 40 of the codec's 366 registers changed
after unbinding and binding the card on an MT8196 Chromebook with
nothing plugged in, and the headphone jack was reported as plugged in.
With this patch none of them changed, and the jack was reported
correctly.

Syncing the cache when a card binds fixes the jack detection, but
doesn't restore all of the registers. SAR_IL_CMD_2 and SAR_IL_CMD_3 are
in the patch list, which is only written in the i2c probe, but they're
volatile so they aren't in the cache.

The i2c remove and shutdown callbacks already reset the codec, so don't
do it here. Turn off the headset detection instead, like suspend does.

Fixes: bdd229ab26be ("ASoC: rt5682s: Add driver for ALC5682I-VS codec")
Cc: stable@vger.kernel.org
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 sound/soc/codecs/rt5682s.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/rt5682s.c b/sound/soc/codecs/rt5682s.c
index bace0ad463..ace7451030 100644
--- a/sound/soc/codecs/rt5682s.c
+++ b/sound/soc/codecs/rt5682s.c
@@ -2874,7 +2874,17 @@ static void rt5682s_remove(struct snd_soc_component *component)
 {
 	struct rt5682s_priv *rt5682s = snd_soc_component_get_drvdata(component);
 
-	rt5682s_reset(rt5682s);
+	/*
+	 * Don't reset the codec here. It's set up in the i2c probe, and that
+	 * doesn't run again for the next card.
+	 */
+	rt5682s_set_jack_detect(component, NULL, NULL);
+	cancel_delayed_work_sync(&rt5682s->jd_check_work);
+	if (rt5682s->jack_type)
+		rt5682s->jack_type = rt5682s_headset_detect(component, 0);
+
+	/* jd_check_work or the IRQ may have queued this again */
+	cancel_delayed_work_sync(&rt5682s->jack_detect_work);
 }
 
 #ifdef CONFIG_PM

-- 
2.53.0.697.g625c4fb2daa

