From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:39:03 +0000
Subject: [PATCH v2 4/5] ASoC: rt5651: Don't disable the IRQ twice when
 disabling jack detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-intel-jack-exit-v2-4-cb56a8ceec71@gmail.com>
References: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
In-Reply-To: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=1802;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=irrijEh4SIY8Ac6OgSKJYxjFTzao8ChRu9LdSKal4H0=;
 b=vmPkiOTMBFKD9v/+0dBjL5jGfDB/feeZhi5x5wQXWBBe4qFlcyG0XdvHPloAjFGJq88DaX1QA
 EXiBYOP/RWKCkKtceTTThi6X9N0A4GA+uXXFnKeHLCV5Ry47Isp78qx
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

The rt5651 IRQ is requested with IRQF_NO_AUTOEN and is enabled only by
rt5651_enable_jack_detect(), once a jack-detect source has been set up.
rt5651_disable_jack_detect() calls disable_irq() unconditionally, so a
set_jack(NULL) while jack detection is already off leaves the IRQ with
an extra disable depth. The next enable_irq() then doesn't enable it and
jack detection stays dead until the driver is reloaded.

This happens with bytcr_rt5651 when the card is unbound after a system
suspend, before the deferred resume work has re-enabled jack detection:
the suspend_pre callback has already called set_jack(NULL), and the
exit callback added by the next patch calls it again.

rt5651->hp_jack is only set when the IRQ gets enabled, so return early
if it is NULL, like rt5640 and es8316 do.

Sashiko pointed this out while reviewing the bytcr_rt5651 patch.

Fixes: 34c906ddacd2 ("ASoC: rt5651: Allow disabling jack-detect by calling set_jack(NULL)")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/codecs/rt5651.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/sound/soc/codecs/rt5651.c b/sound/soc/codecs/rt5651.c
index 1115a1b14d1d..9983d81806cb 100644
--- a/sound/soc/codecs/rt5651.c
+++ b/sound/soc/codecs/rt5651.c
@@ -1971,6 +1971,9 @@ static void rt5651_disable_jack_detect(struct snd_soc_component *component)
 {
 	struct rt5651_priv *rt5651 = snd_soc_component_get_drvdata(component);
 
+	if (!rt5651->hp_jack)
+		return;
+
 	disable_irq(rt5651->irq);
 	rt5651_cancel_work(rt5651);
 

-- 
2.34.1

