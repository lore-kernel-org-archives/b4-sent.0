From: Ken Tobias <l1a-kernel@proton.me>
Date: Wed, 09 Dec 2026 11:00:31 -0800
Subject: [PATCH] ASoC: tas2783-sdw: restore speaker volume and amp gain on
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-fix-tas2783-restore-volume-on-resume-v1-1-b9d51918e50d@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3NwQqDMAyA4VcJORuw3VxnX0V2qC5qYGtH4kQQ3
 3242893+Xc0VmHDCDsqr2JSMkZwFeAwpzwxyRMjoK/9zfm6pVE2WpL5cL+Qsi1Fmdby+r6ZSj7
 lrGvoUzO41IemxQrwozzK9t90j+P4ATsCSbl2AAAA
X-Change-ID: 20261209-fix-tas2783-restore-volume-on-resume-47ba5c1ab759
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Andrey Golovko <andrey.golovko@gmail.com>
Cc: linux-sound@vger.kernel.org, Lee Mann <leepaulmann@gmail.com>, 
 stable@vger.kernel.org, Ken Tobias <l1a-kernel@proton.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796842834; l=9412;
 i=l1a-kernel@proton.me; s=20261209; h=from:subject:message-id;
 bh=JoJdFS16dAQKthoRwVcCsEmXDsfFbdtobQY8CMACTZk=;
 b=WTnb0rKYd7dQy9hRcSuhiOX6fG2VKTy7vTOz+Wtq07c3O9YKbLtpHtjKQe+FuD4WxNyUpPa/8
 xGH0Da5xHeqCVVNdxEgOkvOhjs2qBnLijUnbccVEdj94sM300fvFJlK
X-Developer-Key: i=l1a-kernel@proton.me; a=ed25519;
 pk=uxn6RP09DIvpQtCeQpNZXGrr34vZnNregMDQ7MZiHMI=
X-Endpoint-Received: by B4 Relay for l1a-kernel@proton.me/20261209 with auth_id=1813
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the TAS2783 loses power during s2idle, tas_update_status() drops the
stale regcache via regcache_drop_region(0, UINT_MAX) and tas_io_init()
issues TAS2783_SW_RESET (followed by firmware load and init writes). That
resets Speaker Volume (TAS2783_DVC_LVL) to 0x00 (0 dB) and Amp Volume
(TAS2783_AMP_LEVEL) to 0x28 (+21 dB), while userspace / PipeWire still
retains its lower pre-suspend mixer setting. Playback on wake therefore
starts at full gain until the next volume change.

Replaying the entire regcache via regcache_sync() after reset is not
suitable here because tas_update_status() and tas2783_fw_ready()
intentionally drop the cache across TAS2783_SW_RESET and firmware/init
writes. Instead, mirror the pattern already needed for cluster state:

- Compute the raw register value directly from validated ucontrol inputs
  in tas2783_digital_putvol() and tas2783_amp_putvol(), serialize the
  ALSA put and tas2783_restore_user_state() under user_state_lock, and
  record the shadow value only when snd_soc_put_volsw() returns >= 0.
  (regmap-sdw-mbq uses sdw_{read,write}_no_pm() only, so holding
  user_state_lock across those writes cannot deadlock with PM.)
- Re-apply TAS2783_DVC_LVL via regmap_write() and TAS2783_AMP_LEVEL via
  regmap_write_bits(..., TAS2783_AMP_LEVEL_MASK, ...) after
  tas_io_init(), preserving non-gain bits in register 0x03 while still
  forcing a bus write.
- Split a tas2783_sdca_dev_system_resume() wrapper for SYSTEM_SLEEP_PM_OPS
  that restores shadow state when hw_init is already true, covering cases
  where power loss occurred without passing through UNATTACHED re-init
  while avoiding redundant SoundWire writes on runtime PM wakes.

Testing and tool disclosure
(per Documentation/process/generated-content.rst):
- Compile-tested this patch with W=1 on broonie/sound for-linus under
  both PM_SLEEP=y and PM_SLEEP=n, and verified clean application onto
  for-next.
- Booted and live-tested this rebased tree (7.4.0-rc6 without DKMS) on
  an ASUS ProArt PX13 HN7306EAC running Fedora 45 x86_64 across a
  2-minute s2idle cycle, confirming stereo playback and preserved low
  speaker volume on wake with no SoundWire/tas2783 kernel errors, in
  addition to multi-cycle s2idle testing of the equivalent DKMS
  backport on Fedora kernels 7.3.7 and 7.3.8.
- Gemini 4 Neon assisted with code hardening (ucontrol bounds
  conversion, mutex serialization, masked AMP_LEVEL write,
  SYSTEM_SLEEP_PM_OPS split), build verification, and drafting this
  changelog; the human author reviewed the patch and performed the
  hardware suspend/resume tests.

Fixes: b627da430357 ("ASoC: tas2783-sdw: drop stale regcache on uninitialized re-attach")
Link: https://github.com/ftoleedo/px13-audio-fix/pull/7
Cc: stable@vger.kernel.org
Signed-off-by: Ken Tobias <l1a-kernel@proton.me>
---
 sound/soc/codecs/tas2783-sdw.c | 128 +++++++++++++++++++++++++++++++++++++++--
 1 file changed, 123 insertions(+), 5 deletions(-)

diff --git a/sound/soc/codecs/tas2783-sdw.c b/sound/soc/codecs/tas2783-sdw.c
index 0dcc0e64b963..a76ec5f78c3f 100644
--- a/sound/soc/codecs/tas2783-sdw.c
+++ b/sound/soc/codecs/tas2783-sdw.c
@@ -20,6 +20,7 @@
 #include <linux/firmware.h>
 #include <linux/init.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
 #include <sound/pcm_params.h>
 #include <linux/pm.h>
 #include <linux/pm_runtime.h>
@@ -84,6 +85,18 @@ struct tas2783_prv {
 	struct calibration_data cali_data;
 	struct sdw_slave *sdw_peripheral;
 	struct sdca_function_data *sa_func_data;
+	/*
+	 * Last userspace mixer values written to the codec, re-applied after
+	 * every (re-)initialisation or system resume: uninitialized re-attach
+	 * drops the regcache and replays TAS2783_SW_RESET, which leaves DVC
+	 * and amp gain at hardware defaults (0 dB / +21 dB) while userspace
+	 * still expects its pre-suspend volume.
+	 */
+	struct mutex user_state_lock;
+	unsigned int user_dvc;
+	bool user_dvc_set;
+	unsigned int user_amp;
+	bool user_amp_set;
 	enum sdw_slave_status status;
 	/* calibration */
 	struct mutex calib_lock;
@@ -536,10 +549,48 @@ static s32 tas2783_digital_getvol(struct snd_kcontrol *kcontrol,
 	return snd_soc_get_volsw(kcontrol, ucontrol);
 }
 
+static int tas2783_volsw_to_raw(const struct soc_mixer_control *mc,
+				long uval, unsigned int *raw)
+{
+	unsigned int val;
+
+	if (uval < 0 || uval > mc->max - mc->min)
+		return -EINVAL;
+
+	val = mc->invert ? (unsigned int)(mc->max - uval) :
+			   (unsigned int)(uval + mc->min);
+	*raw = val << mc->shift;
+	return 0;
+}
+
 static s32 tas2783_digital_putvol(struct snd_kcontrol *kcontrol,
 				  struct snd_ctl_elem_value *ucontrol)
 {
-	return snd_soc_put_volsw(kcontrol, ucontrol);
+	struct snd_soc_component *component = snd_kcontrol_chip(kcontrol);
+	struct tas2783_prv *tas_dev = snd_soc_component_get_drvdata(component);
+	struct soc_mixer_control *mc =
+		(struct soc_mixer_control *)kcontrol->private_value;
+	unsigned int raw;
+	s32 ret;
+
+	ret = tas2783_volsw_to_raw(mc, ucontrol->value.integer.value[0], &raw);
+	if (ret)
+		return ret;
+
+	/*
+	 * Serialize the codec write + shadow update against
+	 * tas2783_restore_user_state() and only cache values accepted by ALSA.
+	 * regmap-sdw-mbq uses sdw_{read,write}_no_pm() only, so holding
+	 * user_state_lock here cannot deadlock with runtime/system PM.
+	 */
+	guard(mutex)(&tas_dev->user_state_lock);
+	ret = snd_soc_put_volsw(kcontrol, ucontrol);
+	if (ret >= 0) {
+		tas_dev->user_dvc = raw;
+		tas_dev->user_dvc_set = true;
+	}
+
+	return ret;
 }
 
 static s32 tas2783_amp_getvol(struct snd_kcontrol *kcontrol,
@@ -551,7 +602,49 @@ static s32 tas2783_amp_getvol(struct snd_kcontrol *kcontrol,
 static s32 tas2783_amp_putvol(struct snd_kcontrol *kcontrol,
 			      struct snd_ctl_elem_value *ucontrol)
 {
-	return snd_soc_put_volsw(kcontrol, ucontrol);
+	struct snd_soc_component *component = snd_kcontrol_chip(kcontrol);
+	struct tas2783_prv *tas_dev = snd_soc_component_get_drvdata(component);
+	struct soc_mixer_control *mc =
+		(struct soc_mixer_control *)kcontrol->private_value;
+	unsigned int raw;
+	s32 ret;
+
+	ret = tas2783_volsw_to_raw(mc, ucontrol->value.integer.value[0], &raw);
+	if (ret)
+		return ret;
+
+	guard(mutex)(&tas_dev->user_state_lock);
+	ret = snd_soc_put_volsw(kcontrol, ucontrol);
+	if (ret >= 0) {
+		tas_dev->user_amp = raw & TAS2783_AMP_LEVEL_MASK;
+		tas_dev->user_amp_set = true;
+	}
+
+	return ret;
+}
+
+/* Re-apply what userspace asked for, after init or system resume reset it. */
+static void tas2783_restore_user_state(struct tas2783_prv *tas_dev)
+{
+	int ret;
+
+	guard(mutex)(&tas_dev->user_state_lock);
+
+	if (tas_dev->user_dvc_set) {
+		ret = regmap_write(tas_dev->regmap, TAS2783_DVC_LVL,
+				   tas_dev->user_dvc);
+		if (ret)
+			dev_warn(tas_dev->dev, "dvc restore failed: %d\n", ret);
+	}
+
+	if (tas_dev->user_amp_set) {
+		ret = regmap_write_bits(tas_dev->regmap, TAS2783_AMP_LEVEL,
+					TAS2783_AMP_LEVEL_MASK,
+					tas_dev->user_amp);
+		if (ret)
+			dev_warn(tas_dev->dev, "amp level restore failed: %d\n",
+				 ret);
+	}
 }
 
 static const struct snd_kcontrol_new tas2783_snd_controls[] = {
@@ -1178,8 +1271,29 @@ static s32 tas2783_sdca_dev_resume(struct device *dev)
 	return 0;
 }
 
+static s32 tas2783_sdca_dev_system_resume(struct device *dev)
+{
+	struct tas2783_prv *tas_dev = dev_get_drvdata(dev);
+	s32 ret;
+
+	ret = tas2783_sdca_dev_resume(dev);
+	if (ret)
+		return ret;
+
+	/*
+	 * Belt-and-suspenders: if the amp lost power during s2idle without
+	 * going through UNATTACHED -> tas_io_init(), the clean regcache would
+	 * skip DVC_LVL/AMP_LEVEL and leave full gain in hardware.
+	 */
+	if (tas_dev->hw_init)
+		tas2783_restore_user_state(tas_dev);
+
+	return 0;
+}
+
 static const struct dev_pm_ops tas2783_sdca_pm = {
-	SYSTEM_SLEEP_PM_OPS(tas2783_sdca_dev_system_suspend, tas2783_sdca_dev_resume)
+	SYSTEM_SLEEP_PM_OPS(tas2783_sdca_dev_system_suspend,
+			    tas2783_sdca_dev_system_resume)
 	RUNTIME_PM_OPS(tas2783_sdca_dev_suspend, tas2783_sdca_dev_resume, NULL)
 };
 
@@ -1272,11 +1386,13 @@ static s32 tas_io_init(struct device *dev, struct sdw_slave *slave)
 
 		/* Re-active AMP after resume. */
 		regmap_write(tas_dev->regmap, TASDEV_REG_SDW(0, 0, 2), 0);
-		if (ret)
+		if (ret) {
 			dev_err(tas_dev->dev,
 				"init writes failed, err=%d", ret);
-		else
+		} else {
 			tas_dev->hw_init = true;
+			tas2783_restore_user_state(tas_dev);
+		}
 	}
 
 	return ret;
@@ -1451,6 +1567,7 @@ static s32 tas_sdw_probe(struct sdw_slave *peripheral,
 	tas_dev->sdw_peripheral = peripheral;
 	tas_dev->hw_init = false;
 	tas_dev->fw_version = 0;
+	mutex_init(&tas_dev->user_state_lock);
 	mutex_init(&tas_dev->calib_lock);
 	mutex_init(&tas_dev->pde_lock);
 
@@ -1478,6 +1595,7 @@ static void tas_sdw_remove(struct sdw_slave *peripheral)
 	tas_remove(tas_dev);
 	mutex_destroy(&tas_dev->calib_lock);
 	mutex_destroy(&tas_dev->pde_lock);
+	mutex_destroy(&tas_dev->user_state_lock);
 	dev_set_drvdata(&peripheral->dev, NULL);
 }
 

---
base-commit: 29993a4d8c8d0338246ffd01e99e40221fa64d9e
change-id: 20261209-fix-tas2783-restore-volume-on-resume-47ba5c1ab759

Best regards,
-- 
Ken Tobias <l1a-kernel@proton.me>

