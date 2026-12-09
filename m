From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH v2 0/5] ASoC: Intel: Disable jack detection on exit in
 BYT/CHT boards
Date: Wed, 09 Dec 2026 12:38:59 +0000
Message-Id: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAONLGWsC/yXMQQqDMBBG4avIrDvgJCDVq5QubPxtx0qUJBZBv
 LupLr/FextFBEWkptgo4KdRJ59hbgW5T+vfYO2yyZSmElPWrD5h5KF1X8aqia1UUtsed7FCuZo
 Del3P4+N5OS6vAS79N7TvB6f6CL5zAAAA
X-Change-ID: 20261209-intel-jack-exit-316193fe8131
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=2542;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=bM09DcdjZ8qaAu5x+2CaGWPZ28sqdUc2bKQXIqmYQcw=;
 b=4cxML5T8Z5yo19ui0Wkj/m84kH/WNQZaRYDa3Fme1aAMaFl0mWXqjE6CV716NCA6KbdIr+qvO
 XSedo6T2kpxCLq55xPY8HlaakJIqd2++IMVJl6tl93Sx01zw3+Awuuq
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These machine drivers enable jack detection with
snd_soc_component_set_jack() in their dai_link init callback, but never
clear the jack on teardown. bytcht_es8316, bytcr_rt5640 and
bytcr_rt5651 only clear it on suspend. The ASoC core did this for them
until commit 7db53c21b1c3 ("ASoC: core: Remove invalid
snd_soc_component_set_jack call"). Since then the codec can keep
reporting jack events to a jack that was freed with the card.

Add the missing set_jack(NULL) calls to the exit callbacks, as the avs
board drivers already do. Hans found the first three while reviewing the
same fix for bytcr_wm5102:
https://lore.kernel.org/all/04a48b59-07e3-41e5-8070-71b5e3f12acb@kernel.org/
bytcr_rt5651 has the same problem, so 5/5 fixes it too. 4/5 is needed
for that one, see below.

Based on next-20261207. Compile tested on x86_64 (W=1, no new
warnings). I don't have hardware with these codecs.

Changes in v2:
- New 4/5: rt5651_disable_jack_detect() calls disable_irq() even when
  jack detection is already off. With the new exit callback that
  happens if the card is unbound after a suspend, before the deferred
  resume has run, and leaves the IRQ disabled for good. Return early
  in that case, like rt5640 and es8316 already do (Sashiko).
- 5/5 (was 4/4): commit message updated for the above. Code unchanged.
- 3/5: clear the jack after freeing the jack GPIOs, in the reverse
  order of init (Cezary).
- 1/5, 2/5, 3/5, 5/5: add Cezary's Acked-by.
- 1/5, 2/5, 5/5: add Hans's Reviewed-by.
- 1/5: otherwise unchanged. Sashiko's comments on it are about
  cx2072x_set_jack(NULL), which only disables jack detection in the
  codec and keeps the jack GPIO it added until the codec is unbound.
  That isn't new with this patch and needs a separate cx2072x fix.

v1: https://lore.kernel.org/all/20261208111717.1433-1-shyckless@gmail.com/
---
Suyuan Wang (5):
      ASoC: Intel: bytcht_cx2072x: Disable jack detection on exit
      ASoC: Intel: bytcht_es8316: Disable jack detection on exit
      ASoC: Intel: bytcr_rt5640: Disable jack detection on exit
      ASoC: rt5651: Don't disable the IRQ twice when disabling jack detection
      ASoC: Intel: bytcr_rt5651: Disable jack detection on exit

 sound/soc/codecs/rt5651.c               |  3 +++
 sound/soc/intel/boards/bytcht_cx2072x.c |  8 ++++++++
 sound/soc/intel/boards/bytcht_es8316.c  |  2 ++
 sound/soc/intel/boards/bytcr_rt5640.c   |  4 ++++
 sound/soc/intel/boards/bytcr_rt5651.c   | 10 ++++++++++
 5 files changed, 27 insertions(+)

