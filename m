From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Sat, 19 Dec 2026 15:16:34 +0800
Subject: [PATCH 1/2] ALSA: usb-audio: Validate mixer overrides before
 static range quirks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sound-v1-1-958a8bdf2fdd@linux.dev>
References: <20261219-sound-v1-0-958a8bdf2fdd@linux.dev>
In-Reply-To: <20261219-sound-v1-0-958a8bdf2fdd@linux.dev>
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-sound@vger.kernel.org, 
 linux-doc@vger.kernel.org, Takashi Iwai <tiwai@suse.de>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797664775; l=7261;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=Brv2NmlpZlECFZkPoIU799BhG4Yum/WlrH634kxk1NU=;
 b=mY3/5zA7IkSwS4Zs1wR8pobmM/jse0Hn7dmaZXY60UBjb5tjar8r/CfKWZbY8G3MbHpYVBCU/
 TMK+Mj7wx5VC/Tm4Hc0GBY4RxyUk2lkQ2deXDxNG4DCCbEB6urcMK/1
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mixer_range checks the requested minimum against the minimum reported
by the device but uses the resolution after applying quirks. The two
values can refer to different ranges.

For example, the ESS Asus USB DAC reports a minimum of -23040, which
the driver corrects to -90. A user minimum of -1024 still passes the
check and undoes the correction.

Validate the requested minimum against the range left by the
device-specific quirks. Apply the static range table only if the
override is absent or invalid.

Users can still test values below a static minimum without inheriting
the maximum or resolution from the same table entry.

Fixes: d06999ca3187 ("ALSA: usb-audio: allow overriding mixer volume minima")
Link: https://lore.kernel.org/all/sashiko-outbox-267756@kernel.org/
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 Documentation/sound/alsa-configuration.rst | 15 ++++++----
 sound/usb/mixer.c                          | 46 +++++++++++++++---------------
 2 files changed, 32 insertions(+), 29 deletions(-)

diff --git a/Documentation/sound/alsa-configuration.rst b/Documentation/sound/alsa-configuration.rst
index 75cd43045d6e..c93a4dac4e04 100644
--- a/Documentation/sound/alsa-configuration.rst
+++ b/Documentation/sound/alsa-configuration.rst
@@ -2314,12 +2314,15 @@ mixer_range
     device 3302:12c5 to -56.5 dB.  It applies to the master and/or
     per-channel volume controls of that unit, but not to other controls.
 
-    Overrides are applied after the built-in quirks.  The last matching
-    minimum override takes precedence over earlier entries.  The requested
-    minimum must be at least the reported minimum, below both the reported
-    and effective maximums, and aligned with the mixer resolution.
-    An invalid minimum is ignored with a warning.  Malformed entries are
-    ignored with a warning when the mixer is created.
+    Overrides are considered after device-specific quirks and before the
+    built-in range table.  A valid override replaces the entire matching
+    table entry, so the maximum and resolution retain their values from
+    before the table.  The last matching minimum override takes precedence
+    over earlier entries.  The requested minimum must be at least the
+    minimum before the table, below the corresponding maximum, and aligned
+    to the resolution starting from that minimum.  An invalid override is
+    ignored with a warning and the built-in table is used.  Malformed
+    entries are ignored with a warning when the mixer is created.
 
     Overrides are only supported for ordinary volume controls with
     standard dB reporting and a range read during device initialization.
diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index 7c89c24c491d..7d58793d468c 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -1569,60 +1569,57 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 	return 0;
 }
 
-static void apply_mixer_range_override(struct usb_mixer_elem_info *cval,
+static bool apply_mixer_range_override(struct usb_mixer_elem_info *cval,
 				       struct snd_kcontrol *kctl,
 				       const struct usbmix_name_map *map,
-				       const struct usb_mixer_range *reported)
+				       bool have_range)
 {
 	struct usb_mixer_interface *mixer = cval->head.mixer;
 	struct snd_usb_audio *chip = mixer->chip;
 	const struct usb_mixer_range *range;
-	int max;
 
 	range = find_mixer_range_override(cval, kctl, USB_MIXER_RANGE_MIN);
 	if (!range)
-		return;
+		return false;
 
-	if (!reported || (map && map->dB) || cval->min_mute ||
+	if (!have_range || (map && map->dB) || cval->min_mute ||
 	    !mixer_has_standard_tlv(kctl) ||
 	    cval->min != convert_signed_value(cval, cval->min) ||
 	    cval->max != convert_signed_value(cval, cval->max)) {
 		usb_audio_warn(chip, "%d:%d: ignoring %s minimum override on non-standard volume control\n",
 			       cval->head.id, mixer_ctrl_intf(mixer), kctl->id.name);
-		return;
+		return false;
 	}
 
-	max = min(reported->max, cval->max);
-	if (range->min < reported->min || range->min >= max ||
-	    cval->res <= 0 || (range->min - reported->min) % cval->res) {
+	if (range->min < cval->min || range->min >= cval->max ||
+	    cval->res <= 0 || (range->min - cval->min) % cval->res) {
 		usb_audio_warn(chip,
 			       "%d:%d: ignoring %s minimum override %d (range %d/%d/%d)\n",
 			       cval->head.id, mixer_ctrl_intf(mixer),
-			       kctl->id.name, range->min, reported->min, max,
+			       kctl->id.name, range->min, cval->min, cval->max,
 			       cval->res);
-		return;
+		return false;
 	}
 
-	usb_audio_info(chip, "%d:%d: overriding %s minimum from %d to %d\n",
-		       cval->head.id, mixer_ctrl_intf(mixer), kctl->id.name,
-		       cval->min, range->min);
+	usb_audio_info(chip, "%d:%d: using minimum override %d for %s\n",
+		       cval->head.id, mixer_ctrl_intf(mixer), range->min,
+		       kctl->id.name);
 	set_mixer_range(cval, range);
 	cval->max_exposed = 0;
-	update_mixer_db_range(cval);
-	set_mixer_volume_tlv(cval, kctl);
+	return true;
 }
 
 /*
  * Feature Unit quirks may provide their own TLV information or adjust the
- * range used by the mixer.  Apply them before the static and user rules.
+ * range used by the mixer.  Apply them before selecting a range rule.
  */
 static int get_feature_range(struct usb_mixer_elem_info *cval,
 			      struct snd_kcontrol *kctl,
 			      const struct usbmix_name_map *map)
 {
 	struct usb_mixer_interface *mixer = cval->head.mixer;
-	struct usb_mixer_range reported;
 	bool had_standard_tlv = false, special_tlv;
+	bool rule_applied;
 	int ret, db_ret = 0;
 
 	ret = read_mixer_range(cval, 0);
@@ -1630,8 +1627,6 @@ static int get_feature_range(struct usb_mixer_elem_info *cval,
 		return ret;
 
 	if (!ret) {
-		reported.min = cval->min;
-		reported.max = cval->max;
 		snd_usb_mixer_apply_special_range_quirks(cval, kctl);
 		db_ret = update_mixer_db_range(cval);
 	}
@@ -1645,7 +1640,8 @@ static int get_feature_range(struct usb_mixer_elem_info *cval,
 	snd_usb_mixer_fu_apply_quirk(mixer, cval, cval->head.id, kctl);
 
 	if (ret < 0) {
-		apply_mixer_range_override(cval, kctl, map, NULL);
+		/* Warn about matching overrides now, as retries skip them. */
+		apply_mixer_range_override(cval, kctl, map, false);
 		return ret;
 	}
 
@@ -1654,7 +1650,12 @@ static int get_feature_range(struct usb_mixer_elem_info *cval,
 		      (had_standard_tlv ||
 		       (kctl->vd[0].access & SNDRV_CTL_ELEM_ACCESS_TLV_READ));
 
-	if (apply_mixer_range_table(cval, kctl)) {
+	/* A valid user override replaces the entire table entry. */
+	rule_applied = apply_mixer_range_override(cval, kctl, map, true);
+	if (!rule_applied)
+		rule_applied = apply_mixer_range_table(cval, kctl);
+
+	if (rule_applied) {
 		int dbmin = cval->dBmin, dbmax = cval->dBmax;
 
 		db_ret = update_mixer_db_range(cval);
@@ -1669,7 +1670,6 @@ static int get_feature_range(struct usb_mixer_elem_info *cval,
 	if (db_ret < 0)
 		return db_ret;
 
-	apply_mixer_range_override(cval, kctl, map, &reported);
 	init_mixer_values(cval);
 	return 0;
 }

-- 
2.56.1

