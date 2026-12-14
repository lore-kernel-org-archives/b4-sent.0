From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Mon, 14 Dec 2026 11:37:33 +0800
Subject: [PATCH v4 3/4] ALSA: usb-audio: allow overriding mixer volume
 minima
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-sound-rfc-v4-3-80db4d88122d@linux.dev>
References: <20261214-sound-rfc-v4-0-80db4d88122d@linux.dev>
In-Reply-To: <20261214-sound-rfc-v4-0-80db4d88122d@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Chris Chiu <chris.chiu@canonical.com>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 =?utf-8?q?=C3=89tienne_Robert?= <etiennerobert33@gmail.com>, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797219453; l=17202;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=fwRi9/Rt5NIjm2DxGrggex65tacJZEUPF+PjALIf1jU=;
 b=oF3XobbDY5qJKmtxOmCLUAhT24IymE6lyL6naRFeAyjRnWccgXG3myAmnXe9O3PcWiK/QwYo1
 +a7KpYHCJKBCFb1m9L/dSPt3CgCygp6aSWz2BH3lLAVIinz8G54+g+H
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some USB audio devices mute the output over several volume steps even
though these settings are advertised as part of the valid range. Users
need a way to determine corrected ranges before reporting quirks.

Add a read-only mixer_range string parameter for testing corrected
ranges. Parse the comma-separated entries when creating a mixer and
keep the rules matching the device and interface. Ignore malformed
entries with a warning rather than failing the device probe.

Extend the range rule matching to use AudioControl interface and
Feature Unit ID instead of generated ALSA control names. Mark Feature
Unit controls explicitly, as other mixer controls may have the same
numeric selector and value type. Add an ID-based ECHO-A rule as an
example of how a reported user override can be incorporated into the
static table; retain its existing name match for other configurations.

Apply the special Feature Unit quirks before the static range table,
then the user-supplied rule. Restrict user overrides to ordinary
Feature Unit volume controls with standard dB reporting and a range
available at probe. Leave device-specific dB/TLV mappings and
minimum-mute quirks unchanged.

Reject minima outside the reported range or misaligned with the
effective mixer resolution. Recompute both standard dB bounds after
applying an override.

This allows users to test corrected ranges without rebuilding the
driver or disabling hardware volume control.

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/mixer.c              | 315 ++++++++++++++++++++++++++++++++++++++---
 sound/usb/mixer.h              |  13 +-
 sound/usb/quirk/mixers/range.c |   8 +-
 3 files changed, 310 insertions(+), 26 deletions(-)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index 716b7f183e08..98a7021b7d9c 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -28,9 +28,12 @@
  */
 
 #include <linux/bitops.h>
+#include <linux/glob.h>
 #include <linux/init.h>
+#include <linux/kstrtox.h>
 #include <linux/list.h>
 #include <linux/log2.h>
+#include <linux/moduleparam.h>
 #include <linux/slab.h>
 #include <linux/string.h>
 #include <linux/usb.h>
@@ -53,6 +56,100 @@
 #define MAX_ID_ELEMS	256
 #define MAX_UNIT_DEPTH	16
 
+static char *mixer_range = "";
+module_param(mixer_range, charp, 0444);
+MODULE_PARM_DESC(mixer_range, "Override USB mixer ranges (VID:PID:IFACE:UNIT:min=VALUE)");
+
+static int parse_mixer_range_id(const char *str, u16 *id)
+{
+	if (!str)
+		return -EINVAL;
+	if (strstarts(str, "0x") || strstarts(str, "0X"))
+		str += 2;
+	if (strlen(str) != 4 ||
+	    strspn(str, "0123456789abcdefABCDEF") != 4)
+		return -EINVAL;
+
+	return kstrtou16(str, 16, id);
+}
+
+static int parse_mixer_range(char *p, u32 *usb_id,
+			     struct usb_mixer_range *range)
+{
+	char *field;
+	u16 vid, pid;
+	u8 iface, unit;
+	s16 min;
+
+	field = strsep(&p, ":");
+	if (parse_mixer_range_id(field, &vid))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (parse_mixer_range_id(field, &pid))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (!field || kstrtou8(field, 10, &iface))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (!field || kstrtou8(field, 10, &unit) || !unit)
+		return -EINVAL;
+	field = strsep(&p, "=");
+	if (!p || strcmp(field, "min") || kstrtos16(p, 10, &min))
+		return -EINVAL;
+
+	*usb_id = USB_ID(vid, pid);
+	*range = (struct usb_mixer_range) {
+		.iface = iface,
+		.unit = unit,
+		.flags = USB_MIXER_RANGE_MIN,
+		.min = min,
+	};
+	return 0;
+}
+
+/* Parse the read-only module parameter once for each mixer interface. */
+static int parse_mixer_ranges(struct usb_mixer_interface *mixer, int ctrlif)
+{
+	struct snd_usb_audio *chip = mixer->chip;
+	struct usb_mixer_range range;
+	unsigned int count = 1, i = 0;
+	u32 usb_id;
+	char *p, *entry;
+
+	if (!*mixer_range)
+		return 0;
+
+	for (p = mixer_range; *p; p++)
+		if (*p == ',')
+			count++;
+
+	char *options __free(kfree) = kstrdup(mixer_range, GFP_KERNEL);
+	if (!options)
+		return -ENOMEM;
+
+	mixer->range_overrides = kcalloc(count, sizeof(range), GFP_KERNEL);
+	if (!mixer->range_overrides)
+		return -ENOMEM;
+
+	p = options;
+	while ((entry = strsep(&p, ","))) {
+		i++;
+		if (parse_mixer_range(entry, &usb_id, &range)) {
+			usb_audio_warn(chip, "ignoring invalid mixer_range entry %u\n", i);
+			continue;
+		}
+		if (usb_id != chip->usb_id || range.iface != ctrlif)
+			continue;
+		mixer->range_overrides[mixer->num_range_overrides++] = range;
+	}
+
+	if (!mixer->num_range_overrides) {
+		kfree(mixer->range_overrides);
+		mixer->range_overrides = NULL;
+	}
+	return 0;
+}
+
 struct usb_audio_term {
 	int id;
 	int type;
@@ -1148,6 +1245,19 @@ void snd_usb_mixer_elem_free(struct snd_kcontrol *kctl)
  * interface to ALSA control for feature/mixer units
  */
 
+bool snd_usb_mixer_range_matches(struct usb_mixer_elem_info *cval,
+				 struct snd_kcontrol *kctl,
+				 const struct usb_mixer_range *range)
+{
+	if (range->name)
+		return glob_match(range->name, kctl->id.name);
+
+	return cval->is_feature_unit && cval->control == UAC_FU_VOLUME &&
+	       cval->val_type == USB_MIXER_S16 &&
+	       cval->head.id == range->unit &&
+	       mixer_ctrl_intf(cval->head.mixer) == range->iface;
+}
+
 static void set_mixer_range(struct usb_mixer_elem_info *cval,
 			    const struct usb_mixer_range *range)
 {
@@ -1170,12 +1280,51 @@ static bool apply_mixer_range_table(struct usb_mixer_elem_info *cval,
 		return false;
 
 	set_mixer_range(cval, range);
+	/* Keep the cache handling of the legacy name-based quirks. */
+	if (!range->name)
+		cval->max_exposed = 0;
 	usb_audio_dbg(chip, "%d:%d: %s range quirk: %d/%d/%d\n",
 		      cval->head.id, mixer_ctrl_intf(cval->head.mixer),
 		      kctl->id.name, cval->min, cval->max, cval->res);
 	return true;
 }
 
+static const struct usb_mixer_range *
+find_mixer_range_override(struct usb_mixer_elem_info *cval,
+			   struct snd_kcontrol *kctl, unsigned int field)
+{
+	struct usb_mixer_interface *mixer = cval->head.mixer;
+	const struct usb_mixer_range *range;
+	unsigned int i = mixer->num_range_overrides;
+
+	/* The last matching user entry for each range field takes precedence. */
+	while (i) {
+		range = &mixer->range_overrides[--i];
+		if ((range->flags & field) && snd_usb_mixer_range_matches(cval, kctl, range))
+			return range;
+	}
+	return NULL;
+}
+
+static bool mixer_has_standard_tlv(struct snd_kcontrol *kctl)
+{
+	return (kctl->vd[0].access & SNDRV_CTL_ELEM_ACCESS_TLV_CALLBACK) &&
+	       kctl->tlv.c == snd_usb_mixer_vol_tlv;
+}
+
+static void set_mixer_volume_tlv(struct usb_mixer_elem_info *cval,
+				 struct snd_kcontrol *kctl)
+{
+	if (cval->dBmin < cval->dBmax || !cval->initialized) {
+		kctl->tlv.c = snd_usb_mixer_vol_tlv;
+		kctl->vd[0].access |= SNDRV_CTL_ELEM_ACCESS_TLV_READ |
+				      SNDRV_CTL_ELEM_ACCESS_TLV_CALLBACK;
+	} else {
+		kctl->vd[0].access &= ~(SNDRV_CTL_ELEM_ACCESS_TLV_READ |
+				       SNDRV_CTL_ELEM_ACCESS_TLV_CALLBACK);
+	}
+}
+
 /* forcibly initialize the current mixer value; if GET_CUR fails, set to
  * the minimum as default
  */
@@ -1279,10 +1428,9 @@ static void check_volume_control_res(struct usb_mixer_elem_info *cval,
 /*
  * retrieve the minimum and maximum values for the specified control
  */
-static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
-				   int default_min, struct snd_kcontrol *kctl)
+static int read_mixer_range(struct usb_mixer_elem_info *cval, int default_min)
 {
-	int i, idx, ret = 0;
+	int i, ret = 0;
 
 	/* for failsafe */
 	cval->min = default_min;
@@ -1340,11 +1488,11 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 		cval->initialized = 1;
 	}
 
-	if (kctl) {
-		snd_usb_mixer_apply_special_range_quirks(cval, kctl);
-		apply_mixer_range_table(cval, kctl);
-	}
+	return 0;
+}
 
+static int update_mixer_db_range(struct usb_mixer_elem_info *cval)
+{
 	/* USB descriptions contain the dB scale in 1/256 dB unit
 	 * while ALSA TLV contains in 1/100 dB unit
 	 */
@@ -1373,6 +1521,13 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 		}
 	}
 
+	return 0;
+}
+
+static void init_mixer_values(struct usb_mixer_elem_info *cval)
+{
+	int i, idx;
+
 	/* initialize all elements */
 	if (!cval->cmask) {
 		init_cur_mix_raw(cval, 0, 0);
@@ -1393,7 +1548,129 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 	 */
 	if (cval->head.mixer->chip->quirk_flags & QUIRK_FLAG_MIXER_GET_CUR_OK)
 		cval->get_cur_broken = 0;
+}
+
+static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
+				   int default_min, struct snd_kcontrol *kctl)
+{
+	int ret;
+
+	ret = read_mixer_range(cval, default_min);
+	if (ret < 0)
+		return ret;
+	if (kctl) {
+		snd_usb_mixer_apply_special_range_quirks(cval, kctl);
+		apply_mixer_range_table(cval, kctl);
+	}
+	ret = update_mixer_db_range(cval);
+	if (ret < 0)
+		return ret;
+	init_mixer_values(cval);
+	return 0;
+}
+
+static void apply_mixer_range_override(struct usb_mixer_elem_info *cval,
+				       struct snd_kcontrol *kctl,
+				       const struct usbmix_name_map *map,
+				       const struct usb_mixer_range *reported)
+{
+	struct usb_mixer_interface *mixer = cval->head.mixer;
+	struct snd_usb_audio *chip = mixer->chip;
+	const struct usb_mixer_range *range;
+	int max;
+
+	range = find_mixer_range_override(cval, kctl, USB_MIXER_RANGE_MIN);
+	if (!range)
+		return;
+
+	if (!reported || (map && map->dB) || cval->min_mute ||
+	    !mixer_has_standard_tlv(kctl) ||
+	    cval->min != convert_signed_value(cval, cval->min) ||
+	    cval->max != convert_signed_value(cval, cval->max)) {
+		usb_audio_warn(chip, "%d:%d: ignoring %s minimum override on non-standard volume control\n",
+			       cval->head.id, mixer_ctrl_intf(mixer), kctl->id.name);
+		return;
+	}
+
+	max = min(reported->max, cval->max);
+	if (range->min < reported->min || range->min >= max ||
+	    cval->res <= 0 || (range->min - reported->min) % cval->res) {
+		usb_audio_warn(chip,
+			       "%d:%d: ignoring %s minimum override %d (range %d/%d/%d)\n",
+			       cval->head.id, mixer_ctrl_intf(mixer),
+			       kctl->id.name, range->min, reported->min, max,
+			       cval->res);
+		return;
+	}
+
+	usb_audio_info(chip, "%d:%d: overriding %s minimum from %d to %d\n",
+		       cval->head.id, mixer_ctrl_intf(mixer), kctl->id.name,
+		       cval->min, range->min);
+	set_mixer_range(cval, range);
+	cval->max_exposed = 0;
+	update_mixer_db_range(cval);
+	set_mixer_volume_tlv(cval, kctl);
+}
 
+/*
+ * Feature Unit quirks may provide their own TLV information or adjust the
+ * range used by the mixer.  Apply them before the static and user rules.
+ */
+static int get_feature_range(struct usb_mixer_elem_info *cval,
+			      struct snd_kcontrol *kctl,
+			      const struct usbmix_name_map *map)
+{
+	struct usb_mixer_interface *mixer = cval->head.mixer;
+	struct usb_mixer_range reported;
+	bool had_standard_tlv = false, special_tlv;
+	int ret, db_ret = 0;
+
+	ret = read_mixer_range(cval, 0);
+	if (ret < 0 && (ret != -EAGAIN || cval->max <= cval->min))
+		return ret;
+
+	if (!ret) {
+		reported.min = cval->min;
+		reported.max = cval->max;
+		snd_usb_mixer_apply_special_range_quirks(cval, kctl);
+		db_ret = update_mixer_db_range(cval);
+	}
+
+	if (cval->control == UAC_FU_VOLUME) {
+		check_mapped_dB(map, cval);
+		set_mixer_volume_tlv(cval, kctl);
+		had_standard_tlv = mixer_has_standard_tlv(kctl);
+	}
+
+	snd_usb_mixer_fu_apply_quirk(mixer, cval, cval->head.id, kctl);
+
+	if (ret < 0) {
+		apply_mixer_range_override(cval, kctl, map, NULL);
+		return ret;
+	}
+
+	/* Don't replace a device-specific TLV or re-enable one it disabled. */
+	special_tlv = !mixer_has_standard_tlv(kctl) &&
+		      (had_standard_tlv ||
+		       (kctl->vd[0].access & SNDRV_CTL_ELEM_ACCESS_TLV_READ));
+
+	if (apply_mixer_range_table(cval, kctl)) {
+		int dbmin = cval->dBmin, dbmax = cval->dBmax;
+
+		db_ret = update_mixer_db_range(cval);
+		if (cval->control == UAC_FU_VOLUME && map && map->dB) {
+			cval->dBmin = dbmin;
+			cval->dBmax = dbmax;
+		}
+		if (cval->control == UAC_FU_VOLUME && !special_tlv)
+			set_mixer_volume_tlv(cval, kctl);
+	}
+
+	if (db_ret < 0)
+		return db_ret;
+
+	apply_mixer_range_override(cval, kctl, map, &reported);
+	init_mixer_values(cval);
 	return 0;
 }
 
@@ -1801,6 +2078,7 @@ static void __build_feature_ctl(struct usb_mixer_interface *mixer,
 	if (!cval)
 		return;
 	snd_usb_mixer_elem_init_std(&cval->head, mixer, unitid);
+	cval->is_feature_unit = true;
 	cval->control = control;
 	cval->cmask = ctl_mask;
 
@@ -1899,8 +2177,8 @@ static void __build_feature_ctl(struct usb_mixer_interface *mixer,
 		break;
 	}
 
-	/* get min/max values */
-	ret = get_min_max_with_quirks(cval, 0, kctl);
+	/* get min/max values and apply quirks */
+	ret = get_feature_range(cval, kctl, map);
 
 	/* skip a bogus volume range */
 	if ((ret < 0 && ret != -EAGAIN) || cval->max <= cval->min) {
@@ -1911,19 +2189,6 @@ static void __build_feature_ctl(struct usb_mixer_interface *mixer,
 		return;
 	}
 
-
-	if (control == UAC_FU_VOLUME) {
-		check_mapped_dB(map, cval);
-		if (cval->dBmin < cval->dBmax || !cval->initialized) {
-			kctl->tlv.c = snd_usb_mixer_vol_tlv;
-			kctl->vd[0].access |=
-				SNDRV_CTL_ELEM_ACCESS_TLV_READ |
-				SNDRV_CTL_ELEM_ACCESS_TLV_CALLBACK;
-		}
-	}
-
-	snd_usb_mixer_fu_apply_quirk(mixer, cval, unitid, kctl);
-
 	if (check_insane_volume_range(mixer, kctl, cval)) {
 		usb_audio_warn(mixer->chip, "[%d] FU [%s] ch = %d, val = %d/%d/%d\n",
 			       cval->head.id, kctl->id.name, cval->channels,
@@ -3164,6 +3429,7 @@ static void snd_usb_mixer_free(struct usb_mixer_interface *mixer)
 	}
 	usb_free_urb(mixer->rc_urb);
 	kfree(mixer->rc_setup_packet);
+	kfree(mixer->range_overrides);
 	mutex_destroy(&mixer->lock);
 	kfree(mixer);
 }
@@ -3817,6 +4083,11 @@ int snd_usb_create_mixer(struct snd_usb_audio *chip, int ctrlif)
 	mutex_init(&mixer->lock);
 
 	mixer->hostif = &usb_ifnum_to_if(chip->dev, ctrlif)->altsetting[0];
+
+	err = parse_mixer_ranges(mixer, ctrlif);
+	if (err < 0)
+		goto _error;
+
 	switch (get_iface_desc(mixer->hostif)->bInterfaceProtocol) {
 	case UAC_VERSION_1:
 	default:
diff --git a/sound/usb/mixer.h b/sound/usb/mixer.h
index 632589a56db2..ecdc18f6782e 100644
--- a/sound/usb/mixer.h
+++ b/sound/usb/mixer.h
@@ -14,9 +14,11 @@ enum {
 };
 
 struct usb_mixer_range {
-	const char *name;	/* ALSA control name pattern */
+	const char *name;	/* ALSA control name pattern, otherwise iface/unit */
 	unsigned int flags;
 	int min, max, res;
+	u8 iface;
+	u8 unit;
 };
 
 struct usbmix_connector_map {
@@ -40,6 +42,10 @@ struct usb_mixer_interface {
 	/* the usb audio specification version this interface complies to */
 	int protocol;
 
+	/* parsed mixer range overrides for this interface */
+	struct usb_mixer_range *range_overrides;
+	unsigned int num_range_overrides;
+
 	/* optional connector delegation map */
 	const struct usbmix_connector_map *connector_map;
 
@@ -113,9 +119,14 @@ struct usb_mixer_elem_info {
 	u8 get_cur_broken;
 	u8 num_outputs;
 	bool v2_mixer;
+	bool is_feature_unit;
 	void *private_data;
 };
 
+bool snd_usb_mixer_range_matches(struct usb_mixer_elem_info *cval,
+				 struct snd_kcontrol *kctl,
+				 const struct usb_mixer_range *range);
+
 int snd_usb_create_mixer(struct snd_usb_audio *chip, int ctrlif);
 void snd_usb_mixer_disconnect(struct usb_mixer_interface *mixer);
 
diff --git a/sound/usb/quirk/mixers/range.c b/sound/usb/quirk/mixers/range.c
index ec94dd6bbd87..356d5602721d 100644
--- a/sound/usb/quirk/mixers/range.c
+++ b/sound/usb/quirk/mixers/range.c
@@ -5,7 +5,6 @@
  * Copyright (c) 2002 by Takashi Iwai <tiwai@suse.de>
  */
 
-#include <linux/glob.h>
 #include <linux/string.h>
 #include <linux/usb.h>
 
@@ -115,8 +114,11 @@ static const struct usb_mixer_range_map mixer_range_quirks[] = {
 	    .min = -10880 } }, /* Mute below this value */
 	/* TTGK Technology ECHO-A */
 	{ USB_ID(0x3302, 0x12c5),
-	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	  { .iface = 0, .unit = 16, .flags = USB_MIXER_RANGE_MIN,
 	    .min = -14464 } }, /* Mute below -56.5 dB */
+	{ USB_ID(0x3302, 0x12c5),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -14464 } }, /* Preserve the legacy name match */
 };
 
 /* Apply special range quirks before the table-driven ones. */
@@ -179,7 +181,7 @@ snd_usb_mixer_lookup_range_quirk(struct usb_mixer_elem_info *cval,
 		if (mixer_range_quirks[i].usb_id != chip->usb_id)
 			continue;
 		range = &mixer_range_quirks[i].range;
-		if (glob_match(range->name, kctl->id.name))
+		if (snd_usb_mixer_range_matches(cval, kctl, range))
 			return range;
 	}
 	return NULL;

-- 
2.56.1

