From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH v2 0/2] ASoC: tas2552: Fix runtime PM and supply
 refcounting
Date: Thu, 03 Dec 2026 15:12:32 +0400
Message-Id: <20261203-tas2552-rpm-v2-0-7292beb88b1f@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22Nyw6CMBBFf4XM2pJ2eERc8R+GRVumMiY80gJRC
 f9uwa3Lk5x77gaBPFOAW7KBp5UDj0MEvCRgOz08SHAbGVBiqVAqMeuARYHCT73IW1W1RsoMVQ5
 xMXly/Dpr9+bHYTFPsvOROIyOwzz693m3qsP7X16VkAKNtlnuKldeXd2bz6I51TbVBM2+71+i/
 DfKuwAAAA==
X-Change-ID: 20261201-tas2552-rpm-4d19db003214
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Dinghao Liu <dinghao.liu@zju.edu.cn>
Cc: linux-sound@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796296374; l=1660;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=M3W+bvrkTgIYDJ4tT+Uyt0IUvpn6EDJ3BLhN/bEamXo=;
 b=UFz7D27ql5ZY8GhrzIw6QcZoM2GQSN89kaKk5hi69kkSFictUkKKyfEBPEcH89Aok1RHbEZvk
 glxRrfQcbyJDGPKxEKpihie0viLnPMFftBc+hIo77sC3CeDH721M/sF
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two refcounting fixes for tas2552. Patch 1 removes an unmatched runtime
PM put from the I2C probe, which warns about a usage count underflow on
every boot, and disables runtime PM when the probe fails. Patch 2 moves
the supply enable from the component probe to the I2C probe, so that
card rebinds no longer leak supply enables.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

I noticed the problem fixed in patch 2 while reviewing patch 1.

---
Changes in v2:
- Patch 2: enable the supplies in the I2C probe and disable them from a
  devm action instead of in tas2552_component_remove(), which cut the
  power while the device was still runtime active (Sashiko review).
- Link to v1: https://patch.msgid.link/20261201-tas2552-rpm-v1-0-2bac34f9f68f@mbzuai.ac.ae

---
Arina Kharlamova (2):
      ASoC: tas2552: Fix runtime PM usage count underflow in probe
      ASoC: tas2552: Enable the supplies in the I2C probe

 sound/soc/codecs/tas2552.c | 33 ++++++++++++++++++++-------------
 1 file changed, 20 insertions(+), 13 deletions(-)
---
base-commit: fc7af56b230b39863ea6727449269057d85c5253
change-id: 20261201-tas2552-rpm-4d19db003214

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

