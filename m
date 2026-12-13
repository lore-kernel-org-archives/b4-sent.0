From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 00/11] ASoC: mediatek: Add MT6983 audio
Date: Sun, 13 Dec 2026 14:04:44 +0530
Message-Id: <20261213-aries-audio-v1-0-686258d9d0d8@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3USQct3E0pTMfN0UYwPzNAOzRHMTY1MloI6CotS0zAqwadGxEH5
 xaVJWanIJyAil2loAqPtxcW8AAAA=
X-Change-ID: 20261213-aries-audio-d307f06a7435
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150884; l=2766;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=+hJ48fBsMkRt4jmP6QJbG3/3Z495N6kCRpN3mTpNEns=;
 b=jcALjJQbr56RxER61fLMi0LuXyGvZeQX1DNwxzAN2AHru3Bk+OA3YZn+ATPRwL+WpFjZ2EJaD
 kMszNxdpIH/D/2EiIg6sNjNA+PbA/dUb9OUVZAwLW7eizR//8ZTHZ6Q
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Audio for the MediaTek MT6983 (Dimensity 9000), on the OnePlus Pad: four
TFA9874 speaker amplifiers on the enhanced TDM output, and the analog
microphone through the MT6338 codec over MTKAIF.

The MT6983 AFE is close to the MT8192 one and is added to that driver,
after making its SoC differences data.

The MT6338 needs the 26 MHz audio clock from the MT6685 PMIC clock
buffer. That driver depends on the MediaTek SPMI PMIC MFD, which isn't
merged yet, and will follow once it is.

Tested on the OnePlus Pad with PipeWire: speaker playback.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (11):
      dt-bindings: sound: mt8192-afe-pcm: Add MT6983
      dt-bindings: sound: Add MediaTek MT6338
      dt-bindings: sound: Add NXP TFA9873 and TFA9874
      dt-bindings: sound: Add MediaTek MT6983 sound card
      ASoC: mediatek: mt8192: Add SoC specific data
      ASoC: mediatek: mt8192: Allow a private regmap
      ASoC: mediatek: mt8192: Add the enhanced TDM output
      ASoC: mediatek: mt8192: Add MT6983
      ASoC: codecs: Add MediaTek MT6338
      ASoC: codecs: Add NXP TFA9873 and TFA9874
      ASoC: mediatek: Add MT6983 sound card

 .../devicetree/bindings/sound/mediatek,mt6338.yaml |  54 +++
 .../bindings/sound/mediatek,mt6983-sound.yaml      | 108 +++++
 .../devicetree/bindings/sound/mt8192-afe-pcm.yaml  | 378 ++++++++++++------
 .../devicetree/bindings/sound/nxp,tfa9873.yaml     |  67 ++++
 MAINTAINERS                                        |  14 +
 sound/soc/codecs/Kconfig                           |  21 +
 sound/soc/codecs/Makefile                          |   4 +
 sound/soc/codecs/mt6338.c                          | 247 ++++++++++++
 sound/soc/codecs/tfa9873.c                         | 440 +++++++++++++++++++++
 sound/soc/mediatek/Kconfig                         |  11 +
 sound/soc/mediatek/mt8192/Makefile                 |   4 +-
 sound/soc/mediatek/mt8192/mt6983-sound.c           | 199 ++++++++++
 sound/soc/mediatek/mt8192/mt8192-afe-clk.c         |   3 +
 sound/soc/mediatek/mt8192/mt8192-afe-common.h      |  23 ++
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c         | 134 ++++++-
 sound/soc/mediatek/mt8192/mt8192-dai-adda.c        |  34 ++
 sound/soc/mediatek/mt8192/mt8192-dai-etdm.c        | 281 +++++++++++++
 sound/soc/mediatek/mt8192/mt8192-reg.h             |  52 +++
 18 files changed, 1941 insertions(+), 133 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-audio-d307f06a7435

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

