From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:24:07 +0400
Subject: [PATCH 2/2] ASoC: tas2552: Disable supplies on component remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-tas2552-rpm-v1-2-2bac34f9f68f@mbzuai.ac.ae>
References: <20261201-tas2552-rpm-v1-0-2bac34f9f68f@mbzuai.ac.ae>
In-Reply-To: <20261201-tas2552-rpm-v1-0-2bac34f9f68f@mbzuai.ac.ae>
To: Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Dinghao Liu <dinghao.liu@zju.edu.cn>, Shenghao Ding <shenghao-ding@ti.com>, 
 Kevin Lu <kevin-lu@ti.com>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153050; l=1122;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=YirT/h3jkOKd8eHBNGWFSukKyBMMrEa3+Uq2MTASzQI=;
 b=SFsQt2AflKH+M3GG6ftAj+Bkf9cdp/uO+FQRVhs3bHbwkkI4eMvuQMVmbDIw3STs0mFWV4ZNu
 pj6SEA0M9ZyD8bk4s/ZOChFX6yV5dezpRXS6RvijkP0URZMLZfooEf/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tas2552_component_probe() enables the supplies, but
tas2552_component_remove() never disables them. Each card unbind and
rebind raises the regulator enable count by one, the supplies stay on
after the card is gone, and unbinding the codec then hits the
WARN_ON() in _regulator_put().

Disable the supplies in tas2552_component_remove(), as the error path
of tas2552_component_probe() already does.

Fixes: 5df7f71d5cdf ("ASoC: tas2552: Support TI TAS2552 Amplifier")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/tas2552.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/sound/soc/codecs/tas2552.c b/sound/soc/codecs/tas2552.c
index 0f0c6f1afde7..88b40154530e 100644
--- a/sound/soc/codecs/tas2552.c
+++ b/sound/soc/codecs/tas2552.c
@@ -644,6 +644,9 @@ static void tas2552_component_remove(struct snd_soc_component *component)
 	pm_runtime_put(component->dev);
 
 	gpiod_set_value_cansleep(tas2552->enable_gpio, 0);
+
+	regulator_bulk_disable(ARRAY_SIZE(tas2552->supplies),
+			       tas2552->supplies);
 };
 
 #ifdef CONFIG_PM

-- 
Git-157)

