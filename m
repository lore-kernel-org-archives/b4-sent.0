From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:07:00 +0400
Subject: [PATCH 1/6] ASoC: cs35l33: Disable runtime PM on component
 registration failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-rpm-v1-1-477189293ad4@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152210; l=971;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=HcdSKcUMBMXpHlDghDD0qr3N08dE4ZETSJc8SxFRByk=;
 b=oG38oZBCzXxGnvzZrBBs6dzpqQ4T55e75w8FnMVmGGPhmjGb8eccmNz1H1al2w0tHU+ntnoDl
 N43okSPDAdHCVxYCB5dG0VQ4jNrVuCpldqjNjaC1/TvPtWeyD5TT4Yq
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cs35l33_i2c_probe() enables runtime PM before it registers the
component, but the error path of the registration does not disable it
again. remove() is not called after a failed probe, so the next probe
warns about an unbalanced pm_runtime_enable().

Disable runtime PM on that error path.

Fixes: 3333cb7187b9 ("ASoC: cs35l33: Initial commit of the cs35l33 CODEC driver.")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/cs35l33.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/sound/soc/codecs/cs35l33.c b/sound/soc/codecs/cs35l33.c
index 40a3a7449a66..f3d0843fb5fd 100644
--- a/sound/soc/codecs/cs35l33.c
+++ b/sound/soc/codecs/cs35l33.c
@@ -1245,6 +1245,7 @@ static int cs35l33_i2c_probe(struct i2c_client *i2c_client)
 	if (ret < 0) {
 		dev_err(&i2c_client->dev, "%s: Register component failed\n",
 			__func__);
+		pm_runtime_disable(&i2c_client->dev);
 		goto err_enable;
 	}
 

-- 
Git-157)

