From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:07:02 +0400
Subject: [PATCH 3/6] ASoC: cs47l24: Disable runtime PM on probe failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-rpm-v1-3-477189293ad4@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=1453;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=YFPO8uCWl2z/KAhH+hb3RgKzDFsQ+BV/3ip3VZpHOSo=;
 b=2yURfKq+pAd9MD341mq/vNQ6qr44qciNRdqLK0Z/79+h05wmsDprViLY1XM5SR6nzrNZEb+vW
 vb87sDwbeQ/BvrS7TL0hgdOyB1V/aPCd1EDRHm9pMrVhYV+xk6MkxYD
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cs47l24_probe() enables runtime PM and then requests the DSP IRQ and
registers the component. If arizona_request_irq() or
devm_snd_soc_register_component() fails, probe returns the error
without disabling runtime PM. The remove callback is not called after
a failed probe, so runtime PM stays enabled and a later probe of the
device gets the "Unbalanced pm_runtime_enable!" warning.

Disable runtime PM on the probe error paths, as wm5110_probe() does.

Fixes: 6610550c4c26 ("ASoC: cs47l24: Add driver for Cirrus Logic CS47L24 and WM1831 codecs")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/cs47l24.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/cs47l24.c b/sound/soc/codecs/cs47l24.c
index 744a610cd1af..95636e2df08d 100644
--- a/sound/soc/codecs/cs47l24.c
+++ b/sound/soc/codecs/cs47l24.c
@@ -1278,7 +1278,7 @@ static int cs47l24_probe(struct platform_device *pdev)
 				  cs47l24);
 	if (ret != 0) {
 		dev_err(&pdev->dev, "Failed to request DSP IRQ: %d\n", ret);
-		return ret;
+		goto err_pm_disable;
 	}
 
 	ret = arizona_set_irq_wake(arizona, ARIZONA_IRQ_DSP_IRQ1, 1);
@@ -1312,6 +1312,8 @@ err_spk_irqs:
 err_dsp_irq:
 	arizona_set_irq_wake(arizona, ARIZONA_IRQ_DSP_IRQ1, 0);
 	arizona_free_irq(arizona, ARIZONA_IRQ_DSP_IRQ1, cs47l24);
+err_pm_disable:
+	pm_runtime_disable(&pdev->dev);
 
 	return ret;
 }

-- 
Git-157)

