From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH v2 0/2] ASoC: Intel: sof_es8336: Fix GPIO handling on
 unbind and probe errors
Date: Sun, 13 Dec 2026 16:33:56 +0000
Message-Id: <20261213-sof-es8336-v2-0-fb49e8b15276@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPTIHmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3eL8NN3UYgtjYzPdRCNzU2NLM2MTU4skJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAM57wehuAAAA
X-Change-ID: 20261213-sof-es8336-a2753963458b
To: broonie@kernel.org, kai.vehmanen@linux.intel.com, 
 peter.ujfalusi@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 cezary.rojewski@intel.com, liam.r.girdwood@linux.intel.com
Cc: pierre-louis.bossart@linux.dev, mchehab@kernel.org, perex@perex.cz, 
 linux-sound@vger.kernel.org, tgaraev653@gmail.com, 
 linux-kernel@vger.kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797179637; l=1491;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=9H4nH3mWVN9Xgxe462aC0b/EMDmzNiZ/0O1+nHHniVw=;
 b=isvUjtRcJuB/eXLPj+zH/2Arm9nBts9+5kjirZ+viniLPfQ//jFthjXuM4a/m+SfDTsNoDxhW
 5Cc5Kw5hAiKBF/1tB+FgymvsRKF9nuH5EG5+xDG1Sr0y1enH/gD0abL
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the GPIOs of the sof_es8336 machine driver.

1/2 unregisters the card at the start of remove(). With
devm_snd_soc_register_card() the card is unregistered only after
remove() has cancelled pcm_pop_work and put the speakers GPIO, and the
DAPM shutdown during the unregister can queue the work again. remove()
now flushes that work, so the speakers are still switched off.

2/2 puts the headphone GPIO, which is never released, and the speakers
GPIO when getting the headphone GPIO fails.

Tagir Garaev's HWSP RFC [1] also adds the two missing headphone
gpiod_put() calls as part of a larger change. 2/2 is a standalone fix
and also covers the speakers GPIO on the headphone error path.

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1); I don't have the hardware.

[1] https://lore.kernel.org/all/20260614161028.10405-1-tgaraev653@gmail.com/

Changes in v2:
- 1/2: flush pcm_pop_work instead of cancelling it after the card is
  unregistered, so that the work queued by the DAPM shutdown still
  switches the speakers off (Sashiko).
- 2/2: unchanged.
- Link to v1: https://lore.kernel.org/all/20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com/

---
Suyuan Wang (2):
      ASoC: Intel: sof_es8336: Unregister the card before putting the GPIOs
      ASoC: Intel: sof_es8336: Release the headphone GPIO

 sound/soc/intel/boards/sof_es8336.c | 15 ++++++++++-----
 1 file changed, 10 insertions(+), 5 deletions(-)

