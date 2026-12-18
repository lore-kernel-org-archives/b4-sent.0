From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 23:36:43 +0700
Subject: [PATCH 3/3] ASoC: tegra: machine: Add the SHIELD Portable RT5640
 card
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tegra-rt5640-amps-v1-3-8c1d66b818e2@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797611800; l=2579;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=nFyWx4uTJMZN1+uH0yIB7bmSy+s3W3DV9KerP9rsr4w=;
 b=2a6nCt+VWjwMCJfVV0zQsuY59c9DmWY6GutTBLxNkMDQlSzVHy/crCf1CItdtnAdBix9RRxg6
 3NkXHitYECHBswCaT+pPCyzFTtXCL0K9XEbVEt1DuTVu3T5JumOVHK3
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The NVIDIA SHIELD Portable (Tegra114) has an RT5640 for the headphones
and two TFA9887 amplifiers for the speakers, all three on I2S1. Add a
card with the amplifiers on the RT5640 link.

The link is limited to what the amplifiers take, 16 bit up to 48 kHz;
the RT5640 alone goes up to 96 kHz.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 sound/soc/tegra/tegra_asoc_machine.c | 34 ++++++++++++++++++++++++++++++++++
 1 file changed, 34 insertions(+)

diff --git a/sound/soc/tegra/tegra_asoc_machine.c b/sound/soc/tegra/tegra_asoc_machine.c
index b73a6fbee70b..8db63bcacddb 100644
--- a/sound/soc/tegra/tegra_asoc_machine.c
+++ b/sound/soc/tegra/tegra_asoc_machine.c
@@ -904,6 +904,39 @@ static const struct tegra_asoc_data tegra_rt5640_data = {
 	.add_hp_jack = true,
 };
 
+SND_SOC_DAILINK_DEFS(rt5640_tfa989x,
+	DAILINK_COMP_ARRAY(COMP_EMPTY()),
+	DAILINK_COMP_ARRAY(COMP_CODEC(NULL, "rt5640-aif1"),
+			   COMP_CODEC(NULL, "tfa989x-hifi"),
+			   COMP_CODEC(NULL, "tfa989x-hifi")),
+	DAILINK_COMP_ARRAY(COMP_EMPTY()));
+
+static struct snd_soc_dai_link tegra_rt5640_tfa989x_dai = {
+	.name = "RT5640",
+	.stream_name = "RT5640 PCM",
+	.init = tegra_asoc_machine_init,
+	.dai_fmt = SND_SOC_DAIFMT_I2S |
+		   SND_SOC_DAIFMT_NB_NF |
+		   SND_SOC_DAIFMT_CBC_CFC,
+	SND_SOC_DAILINK_REG(rt5640_tfa989x),
+};
+
+static struct snd_soc_card snd_soc_tegra_rt5640_tfa989x = {
+	.components = "codec:rt5640",
+	.dai_link = &tegra_rt5640_tfa989x_dai,
+	.num_links = 1,
+	.fully_routed = true,
+};
+
+static const struct tegra_asoc_data tegra_rt5640_tfa989x_data = {
+	.mclk_rate = tegra_machine_mclk_rate_256,
+	.card = &snd_soc_tegra_rt5640_tfa989x,
+	.add_common_dapm_widgets = true,
+	.add_common_controls = true,
+	.add_common_snd_ops = true,
+	.add_hp_jack = true,
+};
+
 /* RT5677 machine */
 
 SND_SOC_DAILINK_DEFS(rt5677_aif1,
@@ -1216,6 +1249,7 @@ static const struct of_device_id tegra_machine_of_match[] = {
 	{ .compatible = "nvidia,tegra-audio-max98090", .data = &tegra_max98090_data },
 	{ .compatible = "nvidia,tegra-audio-rt5631", .data = &tegra_rt5631_data },
 	{ .compatible = "nvidia,tegra-audio-rt5640", .data = &tegra_rt5640_data },
+	{ .compatible = "nvidia,tegra-audio-rt5640-roth", .data = &tegra_rt5640_tfa989x_data },
 	{ .compatible = "nvidia,tegra-audio-rt5677", .data = &tegra_rt5677_data },
 	{ .compatible = "nvidia,tegra-audio-sgtl5000", .data = &tegra_sgtl5000_data },
 	{ .compatible = "nvidia,tegra-audio-trimslice", .data = &tegra_trimslice_data },

-- 
2.56.1

