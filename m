From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 23:36:42 +0700
Subject: [PATCH 2/3] ASoC: tegra: machine: Read nvidia,audio-codec as a
 list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tegra-rt5640-amps-v1-2-8c1d66b818e2@gmail.com>
References: <20261218-tegra-rt5640-amps-v1-0-8c1d66b818e2@gmail.com>
In-Reply-To: <20261218-tegra-rt5640-amps-v1-0-8c1d66b818e2@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, 
 Svyatoslav Ryhel <clamor95@gmail.com>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>
Cc: Thierry Reding <thierry.reding@gmail.com>, linux-sound@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797611800; l=2247;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=vXA9lgWQxILBigx+MsZyS904RTveH2429CkDMXxOoBs=;
 b=MdnqlJ2pT+JiE1zJXhufXQn9wAhJ0+xvCy5yRaiGXE5ES9lbEP0JKcunik92dI5a56E9Yy0Lf
 8B2ycG38+giBsnQqh8AEdDAc2GioPj6s9FIhPyjNLALW8ohq/dDYaoI
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fill every codec slot of the DAI link from nvidia,audio-codec instead of
the first one only. Cards with a single codec are unaffected.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 sound/soc/tegra/tegra_asoc_machine.c | 19 +++++++++++--------
 1 file changed, 11 insertions(+), 8 deletions(-)

diff --git a/sound/soc/tegra/tegra_asoc_machine.c b/sound/soc/tegra/tegra_asoc_machine.c
index fcb5ff58414c..b73a6fbee70b 100644
--- a/sound/soc/tegra/tegra_asoc_machine.c
+++ b/sound/soc/tegra/tegra_asoc_machine.c
@@ -454,12 +454,12 @@ static void tegra_machine_node_release(void *of_node)
 }
 
 static struct device_node *
-tegra_machine_parse_phandle(struct device *dev, const char *name)
+tegra_machine_parse_phandle(struct device *dev, const char *name, int index)
 {
 	struct device_node *np;
 	int err;
 
-	np = of_parse_phandle(dev->of_node, name, 0);
+	np = of_parse_phandle(dev->of_node, name, index);
 	if (!np) {
 		dev_err(dev, "Property '%s' missing or invalid\n", name);
 		return ERR_PTR(-EINVAL);
@@ -572,23 +572,26 @@ static int tegra_asoc_machine_probe(struct platform_device *pdev)
 		if (err)
 			return err;
 
-		np_ac97 = tegra_machine_parse_phandle(dev, "nvidia,ac97-controller");
+		np_ac97 = tegra_machine_parse_phandle(dev, "nvidia,ac97-controller", 0);
 		if (IS_ERR(np_ac97))
 			return PTR_ERR(np_ac97);
 
 		card->dai_link->cpus->of_node = np_ac97;
 		card->dai_link->platforms->of_node = np_ac97;
 	} else {
-		np_codec = tegra_machine_parse_phandle(dev, "nvidia,audio-codec");
-		if (IS_ERR(np_codec))
-			return PTR_ERR(np_codec);
+		for (int i = 0; i < card->dai_link->num_codecs; i++) {
+			np_codec = tegra_machine_parse_phandle(dev, "nvidia,audio-codec", i);
+			if (IS_ERR(np_codec))
+				return PTR_ERR(np_codec);
 
-		np_i2s = tegra_machine_parse_phandle(dev, "nvidia,i2s-controller");
+			card->dai_link->codecs[i].of_node = np_codec;
+		}
+
+		np_i2s = tegra_machine_parse_phandle(dev, "nvidia,i2s-controller", 0);
 		if (IS_ERR(np_i2s))
 			return PTR_ERR(np_i2s);
 
 		card->dai_link->cpus->of_node = np_i2s;
-		card->dai_link->codecs->of_node = np_codec;
 		card->dai_link->platforms->of_node = np_i2s;
 	}
 

-- 
2.56.1

