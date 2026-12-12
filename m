From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH 0/2] ASoC: Intel: sof_es8336: Fix GPIO handling on unbind
 and probe errors
Date: Sat, 12 Dec 2026 11:38:14 +0000
Message-Id: <20261212-sof-es8336-v1-0-105a0c5eb72c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACcyHWsC/yXMQQ5AMBBA0avIrDUxFSWuIhZtDcYC6SAScXfF8
 i3+v0AoMAnUyQWBDhZe5ghME/CjnQdS3EWDzrRBjVrJ0iuSKs+NMtYVzmeIZUkQgzVQz+c3a9r
 fsruJ/PYe4L4fOyqAIm4AAAA=
X-Change-ID: 20261212-sof-es8336-6ab5bc01177e
To: broonie@kernel.org, yung-chuan.liao@linux.intel.com, 
 peter.ujfalusi@linux.intel.com, cezary.rojewski@intel.com, 
 kai.vehmanen@linux.intel.com, liam.r.girdwood@linux.intel.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, tiwai@suse.com, 
 tgaraev653@gmail.com, pierre-louis.bossart@linux.dev, 
 linux-sound@vger.kernel.org, mchehab@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797075495; l=1108;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Fvuv/4OPVpW4Umd3qZ2koq5NY1cZH+IEEFbqJos3aGI=;
 b=NxSy4LF2YQCSDMxYiXL9zTvdoL+f5OC2d4YX41wX4XDvAuFgil+QLSo7RzY8cTrERcIMWmJMn
 BCX4VfLfJ/RAL9wFTyTEjK0MJ1nccYRkg8w5rGT6ZOmfwaU9Z51nqYX
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the GPIOs of the sof_es8336 machine driver.

1/2 unregisters the card at the start of remove(). With
devm_snd_soc_register_card() the card is unregistered only after
remove() has cancelled pcm_pop_work and put the speakers GPIO, and the
DAPM shutdown during the unregister can queue the work again.

2/2 puts the headphone GPIO, which is never released, and the speakers
GPIO when getting the headphone GPIO fails.

Tagir Garaev's HWSP RFC [1] also adds the two missing headphone
gpiod_put() calls as part of a larger change. 2/2 is a standalone fix
and also covers the speakers GPIO on the headphone error path.

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1); I don't have the hardware.

[1] https://lore.kernel.org/all/20260614161028.10405-1-tgaraev653@gmail.com/

---
Suyuan Wang (2):
      ASoC: Intel: sof_es8336: Unregister the card before putting the GPIOs
      ASoC: Intel: sof_es8336: Release the headphone GPIO

 sound/soc/intel/boards/sof_es8336.c | 13 +++++++++----
 1 file changed, 9 insertions(+), 4 deletions(-)

