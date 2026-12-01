From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:07:04 +0400
Subject: [PATCH 5/6] ASoC: codecs: rtq9128: Drop runtime PM reference on
 probe errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-rpm-v1-5-477189293ad4@mbzuai.ac.ae>
References: <20261201-s2p-asoc-rpm-v1-0-477189293ad4@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-rpm-v1-0-477189293ad4@mbzuai.ac.ae>
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Zhang Yi <zhangyi@everest-semi.com>, Oder Chiou <oder_chiou@realtek.com>, 
 ChiYuan Huang <cy_huang@richtek.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 linux-arm-msm@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=1713;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=U8PztCVEeiiGCg6BWVTLpQz9qXG7l5S9dT2jhHybOcU=;
 b=DCdr/7N55xf50vYrfqazesUrgz9Dq6YqQasT1q/XdkVukkxRCgjLc8AW67+B8qYTQFOA/gP4/
 Z1zlN6+Nq0PCEqxJZt3SVA7RBV4YY6gxNiWzt4/Zpp5qKM3Rqc+JrIx
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtq9128_component_probe() takes a runtime PM reference with
pm_runtime_resume_and_get() and then writes the init table and, for
RTQ9154, the AUTO ULQM register. If one of these
snd_soc_component_write() calls fails, the function returns without
calling pm_runtime_put(). The usage count stays raised and the device
cannot runtime suspend.

Leave through a common exit that drops the reference on these error
paths as well.

Fixes: 736064c64cf3 ("ASoC: codecs: Add Richtek rtq9128 audio amplifier support")
Fixes: 6be9ea62afed ("ASoC: codecs: rtq9128: Add compatible changes for rtq9154")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/rtq9128.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/sound/soc/codecs/rtq9128.c b/sound/soc/codecs/rtq9128.c
index a6d4a81ff181..8635ccba39a5 100644
--- a/sound/soc/codecs/rtq9128.c
+++ b/sound/soc/codecs/rtq9128.c
@@ -484,7 +484,7 @@ static int rtq9128_component_probe(struct snd_soc_component *comp)
 	for (i = 0, curr = table; i < table_size; i++, curr++) {
 		ret = snd_soc_component_write(comp, curr->reg, curr->val);
 		if (ret < 0)
-			return ret;
+			goto out_put;
 	}
 
 
@@ -492,13 +492,14 @@ static int rtq9128_component_probe(struct snd_soc_component *comp)
 		/* Enable RTQ9154 Specific AUTO ULQM feature */
 		ret = snd_soc_component_write(comp, RTQ9154_REG_AUTOULQM, RTQ9154_AUTOULQM_VAL);
 		if (ret < 0)
-			return ret;
+			goto out_put;
 	}
 
+out_put:
 	pm_runtime_mark_last_busy(comp->dev);
 	pm_runtime_put(comp->dev);
 
-	return 0;
+	return ret;
 }
 
 static const struct snd_soc_component_driver rtq9128_comp_driver = {

-- 
Git-157)

