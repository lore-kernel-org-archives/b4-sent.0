From: "Alex A. Mihaylov" <minimumlaw@rambler.ru>
Date: Thu, 10 Dec 2026 15:20:00 +0300
Subject: [PATCH 1/3] ASoC: tlv320aic32x4: Fix maximum HP driver gain limit
 to +14dB
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tlv320aic32x4-fixes-v1-1-da719255f913@rambler.ru>
References: <20261210-tlv320aic32x4-fixes-v1-0-da719255f913@rambler.ru>
In-Reply-To: <20261210-tlv320aic32x4-fixes-v1-0-da719255f913@rambler.ru>
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 "Alex A. Mihaylov" <minimumlaw@rambler.ru>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905217; l=1346;
 i=minimumlaw@rambler.ru; s=20261210; h=from:subject:message-id;
 bh=sZRNPI5MH4Tmw9mVv2UOfQWhpAXF0Fu1WUtG+NC6WkU=;
 b=TGP5rOyEGEjueL+SSsf2ySDjW3l2+U/oxNpEisFfXCegGr3M8qubcMdGczkuxBQJ8UpAyaPjF
 z33eEwQSzffD4a6fZgQA7bQEUeTrRugJA7YSiRsAuxTTGypP2aVsWIz
X-Developer-Key: i=minimumlaw@rambler.ru; a=ed25519;
 pk=i0ApWt9Y9H+PQlEAgMFGcUuO62sOAccYMwNok0JTlhg=
X-Endpoint-Received: by B4 Relay for minimumlaw@rambler.ru/20261210 with auth_id=1824
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Per TI TLV320AIC3204 Application Reference Guide (SLAA463B, sections
5.3.14 and 5.3.15, Page 1 Registers 16 and 17), valid HPL/HPR driver
gain settings span from -6dB (0x3a) to +14dB (0x0e), while values
0x0f..0x1f are reserved and cause severe output distortion.

Fix the maximum control value from 0x1d (+29dB, which applies only to
LOL/LOR line outputs) to 0x0e (+14dB).

Signed-off-by: Alex A. Mihaylov <minimumlaw@rambler.ru>
---
 sound/soc/codecs/tlv320aic32x4.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/soc/codecs/tlv320aic32x4.c b/sound/soc/codecs/tlv320aic32x4.c
index 1695441a1f20..098a6ef63e5e 100644
--- a/sound/soc/codecs/tlv320aic32x4.c
+++ b/sound/soc/codecs/tlv320aic32x4.c
@@ -273,7 +273,7 @@ static const struct snd_kcontrol_new aic32x4_snd_controls[] = {
 	SOC_ENUM("DAC Left Playback PowerTune Switch", l_ptm_enum),
 	SOC_ENUM("DAC Right Playback PowerTune Switch", r_ptm_enum),
 	SOC_DOUBLE_R_S_TLV("HP Driver Gain Volume", AIC32X4_HPLGAIN,
-			   AIC32X4_HPRGAIN, 0, -0x6, 0x1d, 5, 0, tlv_driver_gain),
+			   AIC32X4_HPRGAIN, 0, -0x6, 0x0e, 5, 0, tlv_driver_gain),
 	SOC_DOUBLE_R_S_TLV("LO Driver Gain Volume", AIC32X4_LOLGAIN,
 			   AIC32X4_LORGAIN, 0, -0x6, 0x1d, 5, 0, tlv_driver_gain),
 	SOC_DOUBLE_R("HP DAC Playback Switch", AIC32X4_HPLGAIN,

-- 
2.53.0

