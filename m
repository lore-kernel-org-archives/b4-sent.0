From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH v2 0/2] ASoC: arizona: Disable jack detection on teardown
Date: Mon, 07 Dec 2026 13:54:27 +0000
Message-Id: <20261207-arizona-jack-remove-v2-0-1b6e02205b07@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJO6FmsC/yXMQQ6CMBBG4auQWTsJnYAEr2Jc1Pqjg7E1UyREw
 t2tuvwW762UYYpMh2olw6xZUyyQXUXh5uMVrJdiklr2TuqOvek7Rc+jD3c2PNIMdkPbuw5N20O
 olE/DoMvvejz9nV/nEWH6rmjbPnI/w5t3AAAA
X-Change-ID: 20261207-arizona-jack-remove-1f5917e459e2
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: ckeepax@opensource.cirrus.com, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-kernel@vger.kernel.org, 
 linux-sound@vger.kernel.org, hansg@kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796651668; l=1997;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=LBn6Tpa17JHqoWYEflNmFBx9g6f4rh5imHaVGvsEmvg=;
 b=k8WBG+M8+SUP9Q69UKQBsIRlG8C3Rsp78FFqqSo03teyymOoCjtMOiXXM+EolRZ9Maa27h05X
 a+7OXQHPGB1CozUBVYK0X8I7RMxjPVpzNzOJriHxx5XQ6tktClmVsgb
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The arizona codecs (wm5102, wm5110, wm8997, wm8998) never disable jack
detection when the card or the codec is unbound, so the jack interrupts
and works keep using freed memory. v1 disabled it in the
component_remove callbacks. Sashiko found three more problems, all real:

- On codec unbind, the codec's platform remove callback runs before
  the devm-registered component is removed, and puts the GPIO that the
  jack handlers use. 2/2 now registers the component explicitly and
  unregisters it first in the platform remove callback.
- arizona_jack_disable_jack_detect() leaked the PM reference and left
  the HP clamp set if a headphone measurement was running.
- It also kept the old detection state, so after the card was bound
  again an inserted jack was not reported.

1/2 fixes the last two in arizona_jack_disable_jack_detect(), so that
2/2 can use it on teardown.

Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.

Changes in v2:
- New patch 1/2: finish a running HPDET measurement and reset the
  detection state when disabling jack detection (Sashiko).
- 2/2: register the component explicitly and unregister it first in
  the platform remove callback, so that jack detection is stopped
  through component_remove before the GPIO is put (Sashiko).
- Rebased on next-20261204, which has the arizona cleanup series.

v1: https://lore.kernel.org/all/20261124-arizona-jack-remove-v1-1-11d8ec426a41@gmail.com/
---
Suyuan Wang (2):
      ASoC: arizona-jack: Finish HPDET and reset state when disabling jack detection
      ASoC: arizona: Disable jack detection when the component is removed

 sound/soc/codecs/arizona-jack.c | 21 +++++++++++++++++++++
 sound/soc/codecs/wm5102.c       | 12 ++++++++----
 sound/soc/codecs/wm5110.c       | 12 ++++++++----
 sound/soc/codecs/wm8997.c       | 12 ++++++++----
 sound/soc/codecs/wm8998.c       | 12 ++++++++----
 5 files changed, 53 insertions(+), 16 deletions(-)

