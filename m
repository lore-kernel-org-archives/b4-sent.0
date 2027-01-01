From: Lewis Lakerink <lewis@retsim.com>
Date: Fri, 01 Jan 2027 18:20:20 +1100
Subject: [PATCH 2/2] ASoC: mediatek: mt8196: Turn off the AFE in system
 sleep
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-upstream-mt8196-afe-v1-2-77616eb9d3d5@retsim.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798788023; l=1503;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=5ML8w6mzsCLxxmWcAhxaFBvXptfWi2v9tiXzWr6W8tE=;
 b=frLy+g+T9JKnD0TLNRePh9reNDvdB2kEUHnjNeDQmxnSifCK/TKrDI/95aY3ziWT455LRA0+r
 +SfOzBaREZ+Bi3+6/K68xMYhX9Z34TaB81uF9kReZZ/+KhbD8EZqRdj
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An open stream holds a runtime PM reference on the AFE, and the PM core
skips the AFE in system sleep because it's a syscore device. So if a
stream is open when the system suspends, the AFE stays on and keeps
requesting the 26 MHz clock. The SoC then can't turn that clock off in
s2idle.

Use mtk_afe_suspend() and mtk_afe_resume(), like mt8173 and mt2701 do.
On MT8196 they leave the AFE's power domain on, which matters because
some of the registers that hold a stream's settings are volatile, like
AFE_DL_24CH_CON0. Turning the domain off loses those settings, and
nothing restores them after the sleep.

Fixes: 57513aabfe5b ("ASoC: mediatek: mt8196: add platform driver")
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
 sound/soc/mediatek/mt8196/mt8196-afe-pcm.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c b/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
index 1194f0557e..e29aa46f2d 100644
--- a/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
+++ b/sound/soc/mediatek/mt8196/mt8196-afe-pcm.c
@@ -2283,6 +2283,8 @@ static void mt8196_afe_pcm_free(struct snd_soc_component *component, struct snd_
 static const struct snd_soc_component_driver mt8196_afe_component = {
 	.name = AFE_PCM_NAME,
 	.probe = mt8196_afe_component_probe,
+	.suspend = mtk_afe_suspend,
+	.resume = mtk_afe_resume,
 	.pcm_new = mtk_afe_pcm_new,
 	.pcm_free = mt8196_afe_pcm_free,
 	.open = mt8196_afe_pcm_open,

-- 
2.53.0.697.g625c4fb2daa

