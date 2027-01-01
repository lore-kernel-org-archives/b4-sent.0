From: Lewis Lakerink <lewis@retsim.com>
Date: Fri, 01 Jan 2027 18:20:19 +1100
Subject: [PATCH 1/2] ASoC: mediatek: common: Handle a failed resume in
 mtk_afe_resume()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-upstream-mt8196-afe-v1-1-77616eb9d3d5@retsim.com>
References: <20270101-upstream-mt8196-afe-v1-0-77616eb9d3d5@retsim.com>
In-Reply-To: <20270101-upstream-mt8196-afe-v1-0-77616eb9d3d5@retsim.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Darren Ye <darren.ye@mediatek.com>, Cyril Chao <Cyril.Chao@mediatek.com>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 Lewis Lakerink <lewis@retsim.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798788023; l=1881;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=cChdBuGhU3qo6kkfXdp3yR/FmUm1lXOHJkeSlcvB04s=;
 b=w2IbJb65RwueNvBMTxaf0YVB6FPUaBdNq83qtGAW5BwfKhrQdYRssLFCXfZhyGhOwhs0HFOZM
 wTcdq4r8jpUDGBTJbw8wdCLjJ5KvB71j6OISErpOPJga2s3CkWXSC1G
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_afe_resume() ignores errors from the driver's runtime_resume()
callback. If it fails, the AFE is off, but runtime PM still thinks it's
on. When the stream is closed, runtime PM suspends it and the clocks are
disabled again, even though they're already off.

I tested this on MT8196 by making the callback fail after a sleep with a
stream open. There were warnings about the clocks, and then the kernel
panicked while the audio DSP was being suspended. The DSP shares one of
those clocks, but its driver isn't in mainline yet.

Return the error, and tell runtime PM that the AFE is suspended. The
next user can then try to resume it again.

Fixes: 283b612429a2 ("ASoC: mediatek: implement mediatek common structure")
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 sound/soc/mediatek/common/mtk-afe-fe-dai.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/sound/soc/mediatek/common/mtk-afe-fe-dai.c b/sound/soc/mediatek/common/mtk-afe-fe-dai.c
index 34a6990c49..4da3522ad4 100644
--- a/sound/soc/mediatek/common/mtk-afe-fe-dai.c
+++ b/sound/soc/mediatek/common/mtk-afe-fe-dai.c
@@ -352,12 +352,21 @@ int mtk_afe_resume(struct snd_soc_component *component)
 	struct mtk_base_afe *afe = snd_soc_component_get_drvdata(component);
 	struct device *dev = afe->dev;
 	struct regmap *regmap = afe->regmap;
-	int i;
+	int i, ret;
 
 	if (pm_runtime_status_suspended(dev) || !afe->suspended)
 		return 0;
 
-	afe->runtime_resume(dev);
+	ret = afe->runtime_resume(dev);
+	if (ret) {
+		/* The AFE is off, so stop runtime PM from turning it off again */
+		pm_runtime_disable(dev);
+		pm_runtime_set_suspended(dev);
+		pm_runtime_enable(dev);
+
+		afe->suspended = false;
+		return ret;
+	}
 
 	if (!afe->reg_back_up) {
 		dev_dbg(dev, "%s no reg_backup\n", __func__);

-- 
2.53.0.697.g625c4fb2daa

