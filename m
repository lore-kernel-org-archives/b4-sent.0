From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/6] ASoC: fix error and remove paths in several drivers
Date: Tue, 01 Dec 2026 23:23:31 +0400
Message-Id: <20261201-s2p-asoc-misc-v1-0-eda774714731@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQrCMAyA4VcpORtoI27oq4iHNss0A7fSbCKUv
 btVj9/h/yuYFBWDi6tQ5KWmy9wQDg74Eee7oA7NQJ66QD6gUcZoC+NTjfHIJ5F0DgP3EVqTi4z
 6/v2ut79tS5Pw+p3Avn8ADpRaFXEAAAA=
X-Change-ID: 20261201-s2p-asoc-misc-3c5eeb91dc7a
To: Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Frank Li <Frank.Li@nxp.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, Shawn Guo <shawnguo@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Sugar Zhang <sugar.zhang@rock-chips.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Sameer Pujar <spujar@nvidia.com>, 
 Liam Girdwood <lgirdwood@gmail.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 imx@lists.linux.dev, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-tegra@vger.kernel.org, 
 Wentao Liang <vulab@iscas.ac.cn>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153016; l=1832;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=pnJuP26eUbWWNOka+6Fq006lImXrvr0woEfaV2frx4s=;
 b=/C/T3ga2pejREnuE2ipkH+lPhpI+VGF9NcG04o8DtdSWeWthNFASxgb00RaIRYnBO6iaI+q/T
 35kZlYzWAnQBo8O4gtYk0GAEC/bpWqyfLHIVNflk7lGAv3Fi/BWaPZm
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for resources that are freed twice, left registered or not
released on probe failure and unbind, in bcm63xx-pcm-whistler,
wm8903, mxs-saif, rockchip_pdm and tegra210_ahub.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

The mxs-saif patch also covers the error path fixed by Wentao
Liang's patch; only one of the two is needed:
https://lore.kernel.org/all/20261104024048.1508618-1-vulab@iscas.ac.cn/

To: Liam Girdwood <lgirdwood@gmail.com>

---
Arina Kharlamova (6):
      ASoC: bcm: bcm63xx-pcm-whistler: Fix dma_desc leak and double free
      ASoC: wm8903: Use devm_gpiochip_add_data() to add the GPIO chip
      ASoC: wm8903: Free the IRQ when component registration fails
      ASoC: mxs-saif: Use devm helpers to register mclk
      ASoC: rockchip: rockchip_pdm: Fix unbalanced clk disable in remove
      ASoC: tegra: tegra210_ahub: Depopulate child devices on remove

 sound/soc/bcm/bcm63xx-pcm-whistler.c |  5 +++++
 sound/soc/codecs/wm8903.c            | 17 +++++------------
 sound/soc/mxs/mxs-saif.c             | 21 ++++++++++-----------
 sound/soc/rockchip/rockchip_pdm.c    |  1 -
 sound/soc/tegra/tegra210_ahub.c      |  1 +
 5 files changed, 21 insertions(+), 24 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-s2p-asoc-misc-3c5eeb91dc7a

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

