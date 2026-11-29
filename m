From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:27:30 +0400
Subject: [PATCH] ASoC: Intel: atom: Fix double unlock in sst_register_dsp()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c01-v1-1-12c1ed41896f@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAQBCF4VfZ5trW7hTFq8jFGoNxgXaQkne3u
 PzqP+cC5SisUJkLIh+isswJPjNAY5gHttIlAzosvMfSKq6WnLeBuEPskfLcQarXyL2c31Pd/Na
 9nZi2dw73/QCGWrcMawAAAA==
X-Change-ID: 20261129-s2p-c01-aced22f2c550
To: Cezary Rojewski <cezary.rojewski@intel.com>, 
 Liam Girdwood <liam.r.girdwood@linux.intel.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Bard Liao <yung-chuan.liao@linux.intel.com>, 
 Kai Vehmanen <kai.vehmanen@linux.intel.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, bui duc phuc <phucduc.bui@gmail.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937253; l=1553;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=JT22ENzszfrAov86pHLNLTbElhLN5dtgIgSIrpDW+Sw=;
 b=xdowcsPROS4gqVoVhbM88YCXYwjAN9x6e+3raNDm/Fq4fsyEPHNhvAkXF2iUJI/jBsNW62kWA
 NUN0vpupiSLCCZGM7IUfUnMTBMjf7Pp4adJVSOUTl4yJEWT7X0mA+GK
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 71c0f725d35d ("ASoC: Intel: atom: Use guard() for locking")
replaced the mutex_lock()/mutex_unlock() pair in sst_register_dsp()
with guard(mutex), but left the explicit mutex_unlock() on the -EEXIST
path. When a DSP is already registered, sst_lock is now released twice:
once by hand and once when the guard goes out of scope.

Drop the explicit unlock and let the guard release the mutex.

Fixes: 71c0f725d35d ("ASoC: Intel: atom: Use guard() for locking")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 sound/soc/intel/atom/sst-mfld-platform-pcm.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/sound/soc/intel/atom/sst-mfld-platform-pcm.c b/sound/soc/intel/atom/sst-mfld-platform-pcm.c
index 8c0e4c1d0c0c..bbd43d1b5bfa 100644
--- a/sound/soc/intel/atom/sst-mfld-platform-pcm.c
+++ b/sound/soc/intel/atom/sst-mfld-platform-pcm.c
@@ -37,7 +37,6 @@ int sst_register_dsp(struct sst_device *dev)
 	if (sst) {
 		dev_err(dev->dev, "we already have a device %s\n", sst->name);
 		module_put(dev->dev->driver->owner);
-		mutex_unlock(&sst_lock);
 		return -EEXIST;
 	}
 	dev_dbg(dev->dev, "registering device %s\n", dev->name);

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c01-aced22f2c550

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

