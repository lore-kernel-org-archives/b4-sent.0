From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:07:05 +0400
Subject: [PATCH 6/6] ASoC: codecs: wsa881x: Disable runtime PM on unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-rpm-v1-6-477189293ad4@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=1497;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=k+wtTbJGVvORlDhDKtAK7ZhlhFVAgyOuTIbHfrRmwrE=;
 b=sg/1PMhbBQ3gYB1AMldTI/RKYOirSeglQ+4O0TjNiXdvdvOx3+K7SJSjnUj/tO54nX1+JuvGj
 IB/bsIHxnBBDb58yUVkQnhdwtNskV23g5JKX6lRY8bnf0Gdct8sHq51
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wsa881x_probe() enables runtime PM, but the driver has no remove
callback and nothing disables it on unbind or when
devm_snd_soc_register_component() fails. Runtime PM stays enabled on
the SoundWire device and the next probe prints "Unbalanced
pm_runtime_enable!".

Use devm_pm_runtime_enable(), as wsa883x and wsa884x do. Runtime PM is
then disabled after the component is unregistered and before the
regmap and the powerdown GPIO used by wsa881x_runtime_suspend() are
released.

Fixes: 8dd552458361 ("ASoC: codecs: wsa881x: add runtime pm support")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/wsa881x.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/wsa881x.c b/sound/soc/codecs/wsa881x.c
index f6cba55288e0..d2599b142199 100644
--- a/sound/soc/codecs/wsa881x.c
+++ b/sound/soc/codecs/wsa881x.c
@@ -1110,6 +1110,7 @@ static int wsa881x_probe(struct sdw_slave *pdev,
 {
 	struct wsa881x_priv *wsa881x;
 	struct device *dev = &pdev->dev;
+	int ret;
 
 	wsa881x = devm_kzalloc_obj(dev, *wsa881x);
 	if (!wsa881x)
@@ -1149,7 +1150,9 @@ static int wsa881x_probe(struct sdw_slave *pdev,
 	pm_runtime_use_autosuspend(dev);
 	pm_runtime_mark_last_busy(dev);
 	pm_runtime_set_active(dev);
-	pm_runtime_enable(dev);
+	ret = devm_pm_runtime_enable(dev);
+	if (ret)
+		return ret;
 
 	return devm_snd_soc_register_component(dev,
 					       &wsa881x_component_drv,

-- 
Git-157)

