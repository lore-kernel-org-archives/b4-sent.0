From: Lewis Lakerink <lewis@retsim.com>
Date: Fri, 01 Jan 2027 18:19:10 +1100
Subject: [PATCH] ASoC: mediatek: mt8196: Don't disable the AFE clocks twice
 on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-upstream-mt8196-afe-clks-v1-1-806c2bd8640e@retsim.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBBA4auQWTtJSwgUrkJclGGqo/ylU4wJ4
 e5WXX6L9w5QjsIKXXFA5JeorEuGvRRAd7/cGGXMhtKUjbHG4r5piuxnnJOzbY0+MNL0VKR6dG5
 oqQoNQc63yEHev3V//Vv34cGUvj84zw9DqfsufAAAAA==
X-Change-ID: 20270101-upstream-mt8196-afe-clks-c6d88b9c4f7c
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Darren Ye <darren.ye@mediatek.com>, Cyril Chao <Cyril.Chao@mediatek.com>, 
 Lewis Lakerink <lewis@retsim.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798787958; l=2167;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=Q5eChSW2hKb3DjME4nMtS7jFQNq8ZvvcKL5sKyOL8kU=;
 b=QgEzlFvVuErL/1JCeN02gxgFNC4HnMN4kj4DHwnii2+VgVGTEyCAKCp5xx+tYomF/ItRk7tIk
 bbvjmrj3LkrBsBYNTIa2ia/xHhJWZJ+URhpS4jbISBHRV+A/7KO/L8L
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt8196_afe_pcm_dev_remove() disables the AFE clocks when they're already
off. Either runtime PM has turned them off, or the function has just
called mt8196_afe_runtime_suspend() itself, which does the same.

So the second disable drops references the driver doesn't have.
Unloading the module warns that vlp_audio_h, vlp_aud_intbus and adsp are
already disabled and already unprepared.

Remove the second disable.

Fixes: 57513aabfe5b ("ASoC: mediatek: mt8196: add platform driver")
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
Unloading the driver on my Lenovo Chromebook Plus 14 (MT8196) gave two
warnings for each of the three clocks. With this patch there were none.

There's no device tree for this laptop in mainline yet, so I tested this
on v7.4 with the cabochon/linux rauru-7.3 patches and some local ones. I
built the sound tree's AFE driver as a module for that kernel. On the
sound tree itself I've only compile tested it.

From reading the code, mt8189 looks like it has the same problem. I
don't have one to test on, so I've left it alone.

I used an AI coding assistant to find the bug, write the patch and the
test scripts, and draft the commit message and these notes (see
Documentation/process/generated-content.rst). I've reviewed it all
myself.
---
 sound/soc/mediatek/mt8196/mt8196-afe-pcm.c | 4 ----
 1 file changed, 4 deletions(-)

diff --git a/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c b/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
index 1194f0557e..5e4f45a3ec 100644
--- a/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
+++ b/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
@@ -2487,10 +2487,6 @@ static void mt8196_afe_pcm_dev_remove(struct platform_device *pdev)
 
 	if (!pm_runtime_status_suspended(dev))
 		mt8196_afe_runtime_suspend(dev);
-
-	mt8196_afe_disable_main_clock(afe);
-	/* disable afe clock */
-	mt8196_afe_disable_reg_rw_clk(afe);
 }
 
 static const struct of_device_id mt8196_afe_pcm_dt_match[] = {

---
base-commit: d496a20e49f7b4fe3c376e9364d70e107600b9a4
change-id: 20270101-upstream-mt8196-afe-clks-c6d88b9c4f7c

Best regards,
--  
Lewis Lakerink <lewis@retsim.com>

