From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:10 +0530
Subject: [PATCH v3 01/16] ASoC: mediatek: mt8192: Skip audio pin states a
 board doesn't define
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-1-d756b6ec56c3@yahoo.com>
References: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
In-Reply-To: <20261217-aries-audio-v3-0-d756b6ec56c3@yahoo.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jiaxin Yu <jiaxin.yu@mediatek.com>, Shane Chien <shane.chien@mediatek.com>, 
 Chen-Yu Tsai <wenst@chromium.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, Stephan Gerhold <stephan@gerhold.net>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=1672;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=LspvCp5f0vlDyVzuUg/RODAyTnQnNeT5mX6g3Ew6fCQ=;
 b=QCaOnSrJkCf5U7aRDTNOHmV4LDcoCflb8FvE6qiEjMufwzgl9cPnuKdQrN0kVVEHdTiE02Y0B
 LJWFjJbhYWUAgZ7BRRYwWg7lIMHoyaSIrqRkDP4DdbaUhUMbLso0qoS
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt8192_afe_gpio_select() returns -EIO for a pin state the board doesn't
define, and the ADDA DAI events now propagate that error. Only the
mt8192-mt6359 machine driver looks the per-function pin states up, so
on a board that sets the audio pins up once, with its default pinctrl
state, every ADDA playback and capture start fails:

  mt6983-sound sound: ASoC: PRE_PMU: ADDA Capture Enable event failed: -5

A state that isn't defined has nothing to switch: skip it, as the
events did before they checked the result. pinctrl_select_state()
failures are still returned.

Fixes: eed9414a1b07 ("ASoC: mediatek: mt8192: Propagate mt8192_afe_gpio_request() errors in ADDA DAI")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-gpio.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-gpio.c b/sound/soc/mediatek/mt8192/mt8192-afe-gpio.c
index d2e99c55b8c6..de23acd17316 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-gpio.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-gpio.c
@@ -111,10 +111,14 @@ static int mt8192_afe_gpio_select(struct device *dev,
 		return -EINVAL;
 	}
 
+	/*
+	 * Boards that set the audio pins up once, with a default pinctrl
+	 * state, have no per-function states: nothing to switch then.
+	 */
 	if (!aud_gpios[type].gpio_prepare) {
-		dev_warn(dev, "%s(), error, gpio type %d not prepared\n",
-			 __func__, type);
-		return -EIO;
+		dev_dbg(dev, "%s(), gpio type %d not defined, skipped\n",
+			__func__, type);
+		return 0;
 	}
 
 	ret = pinctrl_select_state(aud_pinctrl,

-- 
2.56.1

