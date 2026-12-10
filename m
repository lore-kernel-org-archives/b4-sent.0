From: Ken Tobias <l1a-kernel@proton.me>
Date: Wed, 09 Dec 2026 19:17:36 -0800
Subject: [PATCH v2] ASoC: tas2783-sdw: restore speaker volume and amp gain
 on resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-fix-tas2783-restore-volume-on-resume-v2-1-ea24eb3c55eb@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5XNQQqDMBCF4auEWTvFSZtqXPUexUXUsQZqIokNF
 vHuJd6gu8cPj2+HyMFyhEbsEDjZaL2DRshCQD8Z92K0AzQCZCnvJEuNo91wNVFW9RUDx9UHxuT
 fn5nRu1zyulWdUT2ZrlIaCgFL4NFuJ/NsCwGTzcfvqSbK9U8gERJ2elCkqWZVDo8l+NW7y8zQH
 sfxA3Hv+VDYAAAA
X-Change-ID: 20261209-fix-tas2783-restore-volume-on-resume-47ba5c1ab759
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Andrey Golovko <andrey.golovko@gmail.com>
Cc: linux-sound@vger.kernel.org, Lee Mann <leepaulmann@gmail.com>, 
 stable@vger.kernel.org, Ken Tobias <l1a-kernel@proton.me>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796872658; l=9923;
 i=l1a-kernel@proton.me; s=20261209; h=from:subject:message-id;
 bh=t8HJ+8GGZ04wciL+H3V3atzGegdPYQWIfr61XFCzyLE=;
 b=4E9d6gSYJdmRY+4/AeaKUpZ5/6gFZKp07PXjANGZG/t9v2epIlv3m6hu9fk7ohWDefMEW0wpF
 FlAQ5hilIrRDN+GlCBkZpCXm8OuaqpUiZ5Ii2aYUY8EZhuRG6KbPiA3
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
- Guard tas_io_init() with pm_runtime_get_noresume() /
  pm_runtime_put_autosuspend() and re-apply TAS2783_DVC_LVL via
  regmap_write() and TAS2783_AMP_LEVEL via regmap_write_bits(...,
  TAS2783_AMP_LEVEL_MASK, ...) before setting hw_init = true, preserving
  non-gain bits in register 0x03 while preventing a suspend cache_only
  race.
- Drop the failed register from regcache via regcache_drop_region() if a
  restore write fails, keeping the maple cache aligned with hardware.

Testing and tool disclosure
(per Documentation/process/generated-content.rst):
- Compile-tested this patch with W=1 on broonie/sound for-linus under
  both PM_SLEEP=y and PM_SLEEP=n, and checked application onto for-next.
- Booted and live-tested this v2 patch on broonie/sound for-linus
  (7.4.0-rc6 without DKMS) on an ASUS ProArt PX13 HN7306EAC running
  Fedora 45 x86_64 across a 3.5-minute s2idle cycle, confirming stereo
  playback, preserved low speaker volume on wake, clean runtime
  autosuspend, and no SoundWire/tas2783 kernel errors, in addition to
  multi-cycle s2idle testing of the equivalent DKMS backport on Fedora
  kernels 7.3.7 and 7.3.8.
- Gemini 4 Neon assisted with code hardening (ucontrol bounds
  conversion, mutex serialization, masked AMP_LEVEL write, runtime PM
  guarding, regcache drop on error), build verification, and drafting
  this changelog; the human author reviewed the patch and performed the
  hardware suspend/resume tests.

Fixes: b627da430357 ("ASoC: tas2783-sdw: drop stale regcache on uninitialized re-attach")
Link: https://github.com/ftoleedo/px13-audio-fix/pull/7
Cc: stable@vger.kernel.org
Signed-off-by: Ken Tobias <l1a-kernel@proton.me>
---
Changes in v2:
- Drop tas2783_sdca_dev_system_resume() and leave tas2783_sdca_pm
  untouched; power loss re-enumerates through tas_update_status() ->
  tas_io_init(), avoiding unclocked no-PM writes on runtime-PM-only
  controllers and unlocked hw_init races with sdw_handle_slave_status().
- Guard tas_io_init() with pm_runtime_get_noresume() /
  pm_runtime_put_autosuspend() and call tas2783_restore_user_state()
  before setting hw_init = true to close the suspend cache_only race.
- Drop the failed register from regcache via regcache_drop_region() on
  restore write failure so the maple cache stays aligned with hardware.
- Link to v1: https://lore.kernel.org/r/20261209-fix-tas2783-restore-volume-on-resume-v1-1-b9d51918e50d@proton.me
---
 sound/soc/codecs/tas2783-sdw.c | 118 +++++++++++++++++++++++++++++++++++++++--
 1 file changed, 113 insertions(+), 5 deletions(-)

diff --git a/sound/soc/codecs/tas2783-sdw.c b/sound/soc/codecs/tas2783-sdw.c
index 0dcc0e64b963..15f400d99e74 100644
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
+	 * every (re-)initialisation: uninitialized re-attach drops the
+	 * regcache and replays TAS2783_SW_RESET, which leaves DVC and amp
+	 * gain at hardware defaults (0 dB / +21 dB) while userspace still
+	 * expects its pre-suspend volume.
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
@@ -551,7 +602,55 @@ static s32 tas2783_amp_getvol(struct snd_kcontrol *kcontrol,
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
+/* Re-apply what userspace asked for, after init reset it. */
+static void tas2783_restore_user_state(struct tas2783_prv *tas_dev)
+{
+	int ret;
+
+	guard(mutex)(&tas_dev->user_state_lock);
+
+	if (tas_dev->user_dvc_set) {
+		ret = regmap_write(tas_dev->regmap, TAS2783_DVC_LVL,
+				   tas_dev->user_dvc);
+		if (ret) {
+			dev_warn(tas_dev->dev, "dvc restore failed: %d\n", ret);
+			regcache_drop_region(tas_dev->regmap, TAS2783_DVC_LVL,
+					     TAS2783_DVC_LVL);
+		}
+	}
+
+	if (tas_dev->user_amp_set) {
+		ret = regmap_write_bits(tas_dev->regmap, TAS2783_AMP_LEVEL,
+					TAS2783_AMP_LEVEL_MASK,
+					tas_dev->user_amp);
+		if (ret) {
+			dev_warn(tas_dev->dev, "amp level restore failed: %d\n",
+				 ret);
+			regcache_drop_region(tas_dev->regmap, TAS2783_AMP_LEVEL,
+					     TAS2783_AMP_LEVEL);
+		}
+	}
 }
 
 static const struct snd_kcontrol_new tas2783_snd_controls[] = {
@@ -1248,12 +1347,13 @@ static s32 tas_io_init(struct device *dev, struct sdw_slave *slave)
 	if (tas_dev->hw_init)
 		return 0;
 
+	pm_runtime_get_noresume(dev);
 	tas_dev->fw_dl_success = false;
 
 	ret = regmap_write(tas_dev->regmap, TAS2783_SW_RESET, 0x1);
 	if (ret) {
 		dev_err(dev, "sw reset failed, err=%d", ret);
-		return ret;
+		goto out;
 	}
 	usleep_range(2000, 2200);
 
@@ -1272,13 +1372,19 @@ static s32 tas_io_init(struct device *dev, struct sdw_slave *slave)
 
 		/* Re-active AMP after resume. */
 		regmap_write(tas_dev->regmap, TASDEV_REG_SDW(0, 0, 2), 0);
-		if (ret)
+		if (ret) {
 			dev_err(tas_dev->dev,
 				"init writes failed, err=%d", ret);
-		else
+		} else {
+			tas2783_restore_user_state(tas_dev);
 			tas_dev->hw_init = true;
+		}
 	}
 
+out:
+	pm_runtime_mark_last_busy(dev);
+	pm_runtime_put_autosuspend(dev);
+
 	return ret;
 }
 
@@ -1451,6 +1557,7 @@ static s32 tas_sdw_probe(struct sdw_slave *peripheral,
 	tas_dev->sdw_peripheral = peripheral;
 	tas_dev->hw_init = false;
 	tas_dev->fw_version = 0;
+	mutex_init(&tas_dev->user_state_lock);
 	mutex_init(&tas_dev->calib_lock);
 	mutex_init(&tas_dev->pde_lock);
 
@@ -1478,6 +1585,7 @@ static void tas_sdw_remove(struct sdw_slave *peripheral)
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

