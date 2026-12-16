From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 02:30:11 +0530
Subject: [PATCH v3 02/16] ASoC: mediatek: mt8192: Fix the AFE unbind and
 rebind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-audio-v3-2-d756b6ec56c3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797454810; l=1821;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=HHSVX6jBJFj7Z8ZMcosQ9zd72Xf28vTa8H47rR/NHL0=;
 b=7zqA67ZgkvQyHL7titCXHAnsQRqgiN0ki52km4EcvBbuHpLXQHLbC+5l+Bxa+T3GYRyl0DszC
 o/RPXZ46Tn6CPoLhFr4XKghmwbGzMu1+niv7zeHRfT2F7kQgWgIAEpq
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe enables runtime PM with devm_pm_runtime_enable(), but the
remove callback still disables it as well. Runtime PM ends up disabled
twice, and the next probe of the device, after a module reload or an
unbind and bind through sysfs, fails:

  mt8192-audio ...: error -EACCES: failed to resume device

The remove callback also disables the AFE clocks after suspending the
device. The clocks are only enabled while the device is runtime active,
so this disables them once more than they were enabled:

  aud_afe already disabled
  WARNING: drivers/clk/clk.c:1258 at clk_core_disable+0xa4/0xc0

Suspend the device in the remove callback if it is active, and leave the
rest to the runtime PM core, like the MT8195 AFE driver does.

Fixes: 125ab5d588b0 ("ASoC: mediatek: mt8192: add platform driver")
Fixes: 7aaaa22de56c ("ASoC: mediatek: mt8192-afe-pcm: Convert to devm_pm_runtime_enable()")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 sound/soc/mediatek/mt8192/mt8192-afe-pcm.c | 6 ------
 1 file changed, 6 deletions(-)

diff --git a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
index d8d75b0b8bdc..c3ff1567bcb6 100644
--- a/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
+++ b/sound/soc/mediatek/mt8192/mt8192-afe-pcm.c
@@ -2306,14 +2306,8 @@ static int mt8192_afe_pcm_dev_probe(struct platform_device *pdev)
 
 static void mt8192_afe_pcm_dev_remove(struct platform_device *pdev)
 {
-	struct mtk_base_afe *afe = platform_get_drvdata(pdev);
-
-	pm_runtime_disable(&pdev->dev);
 	if (!pm_runtime_status_suspended(&pdev->dev))
 		mt8192_afe_runtime_suspend(&pdev->dev);
-
-	/* disable afe clock */
-	mt8192_afe_disable_clock(afe);
 }
 
 static const struct of_device_id mt8192_afe_pcm_dt_match[] = {

-- 
2.56.1

