From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH 0/4] ASoC: Do not leak allocations across card rebind
Date: Tue, 01 Dec 2026 23:11:56 +0400
Message-Id: <20261201-s2p-asoc-bind-v1-0-2f9fb8031225@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAyF4atI1hNogwp6lWEWbY0aF1UaFUG8u
 9VZfg/ef4JyElZoixMS76Iyxwz7KSCMLg6M0mUDGaotGYtKCzqdA3qJHTZ59lRWXDsD+bMk7uV
 4e9/f37r5icP6ROC6bn5Txb5xAAAA
X-Change-ID: 20261201-s2p-asoc-bind-9026b245e6a0
To: Lars-Peter Clausen <lars@metafoo.de>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Linus Walleij <linusw@kernel.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152323; l=1566;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=DJIWmEBB1uB3aeFdtk/b/EsNM7oYJ00wKqYwkKjxM7I=;
 b=FLO/YwE4m6CIgsmRs+YO0zvOOLEp7TdxdMbm8nJCnWhaR7VweHwdGKm3xUtvRqjYh0B/yjPYO
 AZLe5OzKCciDFN0O5ZA2mwfHQuOc0hwIM5wOowMtFkQB232I9qoClzq
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These drivers allocate memory or get a supply with devm in a
callback that runs on every card bind, so each bind adds to what
stays allocated until the device itself is unbound. Move the
allocation to the device probe, or release it in the matching remove.

I found these with spec2patch. I model-checked the probe and remove
paths of each driver with CBMC against formal specifications of the
kernel APIs they call. The specifications are checked against the kernel
source, and some of them are proved in Rocq against a transcription of
the kernel code. I also checked lock usage separately. With the help of
an AI coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

---
Arina Kharlamova (4):
      ASoC: adau7002: Allocate private data in platform probe
      ASoC: codecs: mt6358: Fix Avdd supply leak across card bind/unbind
      ASoC: codecs: twl6040: Allocate private data in the platform probe
      ASoC: ux500: Do not allocate the DMA data on every DAI probe

 sound/soc/codecs/adau7002.c     | 28 +++++++++++-----------------
 sound/soc/codecs/mt6358.c       | 19 +++++++++++++------
 sound/soc/codecs/twl6040.c      | 24 +++++++++++++-----------
 sound/soc/ux500/ux500_msp_dai.c |  9 ++-------
 sound/soc/ux500/ux500_msp_dai.h |  4 ++++
 5 files changed, 43 insertions(+), 41 deletions(-)
---
base-commit: 20ee6031645dbed8ddf8f4833edf415f3760607f
change-id: 20261201-s2p-asoc-bind-9026b245e6a0

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

