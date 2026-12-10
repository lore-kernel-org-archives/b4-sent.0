From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Thu, 10 Dec 2026 12:54:23 +0800
Subject: [PATCH RFC v2 2/4] ALSA: usb-audio: move fixed mixer range quirks
 into a table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sound-rfc-v2-2-945612822bbf@linux.dev>
References: <20261210-sound-rfc-v2-0-945612822bbf@linux.dev>
In-Reply-To: <20261210-sound-rfc-v2-0-945612822bbf@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Chris Chiu <chris.chiu@canonical.com>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796878472; l=13084;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=qcECbKTOv9hbx3zbW6UtKhVSLb5iH1xgvZALR6FuXPU=;
 b=aJDiR7YH7SGZHJZNF6yPeE8zSULpTLb0sGxrTCcMxzF0tpZU9cmDo6mFrt/I5nbrC5XMWaNw5
 fz/EqpVGHtLAJz0VKuPntlDaslEpmwM5pO5BZc+W2pnkZ3dXGm591ez
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Many USB mixer range quirks in volume_control_quirks() match a device
and control name and assign fixed minimum, maximum or resolution
values. Adding another such quirk requires another branch.

Represent these corrections as a table of USB IDs, control name
patterns and range values. Use glob_match() so that plain names retain
exact matching and patterns surrounded by '*' retain the existing
substring matching. Keep the first-match order and use a bit mask to
specify which values to override.

Leave quirks that require conditions on the reported value in
volume_control_quirks(), along with the existing microphone resolution
quirk flags. Apply these before looking up the static table.

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/Kconfig |   1 +
 sound/usb/mixer.c | 279 +++++++++++++++++++++++++++++++-----------------------
 2 files changed, 159 insertions(+), 121 deletions(-)

diff --git a/sound/usb/Kconfig b/sound/usb/Kconfig
index b4588915efa1..8e46bf822e31 100644
--- a/sound/usb/Kconfig
+++ b/sound/usb/Kconfig
@@ -17,6 +17,7 @@ config SND_USB_AUDIO
 	select SND_PCM
 	select SND_UMP if SND_USB_AUDIO_MIDI_V2
 	select BITREVERSE
+	select GLOB
 	select SND_USB_AUDIO_USE_MEDIA_CONTROLLER if MEDIA_CONTROLLER && (MEDIA_SUPPORT=y || MEDIA_SUPPORT=SND_USB_AUDIO)
 	help
 	  Say Y here to include support for USB audio and USB MIDI
diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index cbc91746c619..05998d20a2be 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -28,6 +28,7 @@
  */
 
 #include <linux/bitops.h>
+#include <linux/glob.h>
 #include <linux/init.h>
 #include <linux/list.h>
 #include <linux/log2.h>
@@ -53,6 +54,128 @@
 #define MAX_ID_ELEMS	256
 #define MAX_UNIT_DEPTH	16
 
+enum {
+	USB_MIXER_RANGE_MIN = BIT(0),
+	USB_MIXER_RANGE_MAX = BIT(1),
+	USB_MIXER_RANGE_RES = BIT(2),
+};
+
+#define USB_MIXER_RANGE_ALL (USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX | USB_MIXER_RANGE_RES)
+
+struct usb_mixer_range {
+	const char *name;	/* ALSA control name pattern */
+	unsigned int flags;
+	int min, max, res;
+};
+
+struct usb_mixer_range_map {
+	u32 usb_id;
+	struct usb_mixer_range range;
+};
+
+static const struct usb_mixer_range_map mixer_range_quirks[] = {
+	/* M-Audio Fast Track C400 */
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "Effect Duration", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0x0000, .max = 0xffff, .res = 0x00e6 } },
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "Effect Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0xff } },
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "Effect Feedback Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0xff } },
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "*Effect Return*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb706, .max = 0xff7b, .res = 0x0073 } },
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "*Playback Volume*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb5fb, .max = 0xfcfe, .res = 0x0073 } },
+	{ USB_ID(0x0763, 0x2030),
+	  { .name = "*Effect Send*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb5fb, .max = 0xfcfe, .res = 0x0073 } },
+	/* M-Audio Fast Track C600 */
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "Effect Duration", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0x0000, .max = 0xffff, .res = 0x00e6 } },
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "Effect Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0xff } },
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "Effect Feedback Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0xff } },
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "*Effect Return*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb706, .max = 0xff7b, .res = 0x0073 } },
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "*Playback Volume*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb5fb, .max = 0xfcfe, .res = 0x0073 } },
+	{ USB_ID(0x0763, 0x2031),
+	  { .name = "*Effect Send*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0xb5fb, .max = 0xfcfe, .res = 0x0073 } },
+	/* M-Audio Fast Track Ultra 8R */
+	{ USB_ID(0x0763, 0x2081),
+	  { .name = "Effect Duration", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0x0000, .max = 0x7f00, .res = 0x0100 } },
+	{ USB_ID(0x0763, 0x2081),
+	  { .name = "Effect Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0x7f } },
+	{ USB_ID(0x0763, 0x2081),
+	  { .name = "Effect Feedback Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0x7f } },
+	/* M-Audio Fast Track Ultra */
+	{ USB_ID(0x0763, 0x2080),
+	  { .name = "Effect Duration", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 0x0000, .max = 0x7f00, .res = 0x0100 } },
+	{ USB_ID(0x0763, 0x2080),
+	  { .name = "Effect Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0x7f } },
+	{ USB_ID(0x0763, 0x2080),
+	  { .name = "Effect Feedback Volume", .flags = USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX,
+	    .min = 0x00, .max = 0x7f } },
+	/* CM102-A+/102S+ */
+	{ USB_ID(0x0d8c, 0x0103),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -256 } },
+	/* MS LifeChat LX-3000 Headset */
+	{ USB_ID(0x045e, 0x070f),
+	  { .name = "Speaker Playback Volume", .flags = USB_MIXER_RANGE_RES,
+	    .res = 192 } },
+	/* QuickCam E3500 */
+	{ USB_ID(0x046d, 0x09a4),
+	  { .name = "Mic Capture Volume", .flags = USB_MIXER_RANGE_ALL,
+	    .min = 6080, .max = 8768, .res = 192 } },
+	/* ESS Technology Asus USB DAC */
+	{ USB_ID(0x0495, 0x3042),
+	  { .name = "*Playback Volume*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = -90, .max = 0, .res = 1 } },
+	{ USB_ID(0x0495, 0x3042),
+	  { .name = "*Capture Volume*", .flags = USB_MIXER_RANGE_ALL,
+	    .min = -90, .max = 0, .res = 1 } },
+	/* PDP Riffmaster for PS4/PS5 */
+	{ USB_ID(0x0e6f, 0x024a),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -2560 } }, /* Mute below this value */
+	{ USB_ID(0x0e6f, 0x0249),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -2560 } },
+	/* MOONDROP Quark2 */
+	{ USB_ID(0x3302, 0x12db),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -14208 } }, /* Mute below this value */
+	/* Huawei Technologies Co., Ltd. CM-Q3 */
+	{ USB_ID(0x12d1, 0x3a07),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -11264 } }, /* Mute below this value */
+	/* MOONDROP JU Jiu */
+	{ USB_ID(0x31b2, 0x0111),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -10880 } }, /* Mute below this value */
+	/* TTGK Technology ECHO-A */
+	{ USB_ID(0x3302, 0x12c5),
+	  { .name = "PCM Playback Volume", .flags = USB_MIXER_RANGE_MIN,
+	    .min = -14464 } }, /* Mute below -56.5 dB */
+};
+
 struct usb_audio_term {
 	int id;
 	int type;
@@ -1148,7 +1271,18 @@ void snd_usb_mixer_elem_free(struct snd_kcontrol *kctl)
  * interface to ALSA control for feature/mixer units
  */
 
-/* volume control quirks */
+static void set_mixer_range(struct usb_mixer_elem_info *cval,
+			    const struct usb_mixer_range *range)
+{
+	if (range->flags & USB_MIXER_RANGE_MIN)
+		cval->min = range->min;
+	if (range->flags & USB_MIXER_RANGE_MAX)
+		cval->max = range->max;
+	if (range->flags & USB_MIXER_RANGE_RES)
+		cval->res = range->res;
+}
+
+/* Apply special range quirks before the table-driven ones. */
 static void volume_control_quirks(struct usb_mixer_elem_info *cval,
 				  struct snd_kcontrol *kctl)
 {
@@ -1169,70 +1303,6 @@ static void volume_control_quirks(struct usb_mixer_elem_info *cval,
 	}
 
 	switch (chip->usb_id) {
-	case USB_ID(0x0763, 0x2030): /* M-Audio Fast Track C400 */
-	case USB_ID(0x0763, 0x2031): /* M-Audio Fast Track C600 */
-		if (strcmp(kctl->id.name, "Effect Duration") == 0) {
-			cval->min = 0x0000;
-			cval->max = 0xffff;
-			cval->res = 0x00e6;
-			break;
-		}
-		if (strcmp(kctl->id.name, "Effect Volume") == 0 ||
-		    strcmp(kctl->id.name, "Effect Feedback Volume") == 0) {
-			cval->min = 0x00;
-			cval->max = 0xff;
-			break;
-		}
-		if (strstr(kctl->id.name, "Effect Return") != NULL) {
-			cval->min = 0xb706;
-			cval->max = 0xff7b;
-			cval->res = 0x0073;
-			break;
-		}
-		if ((strstr(kctl->id.name, "Playback Volume") != NULL) ||
-			(strstr(kctl->id.name, "Effect Send") != NULL)) {
-			cval->min = 0xb5fb; /* -73 dB = 0xb6ff */
-			cval->max = 0xfcfe;
-			cval->res = 0x0073;
-		}
-		break;
-
-	case USB_ID(0x0763, 0x2081): /* M-Audio Fast Track Ultra 8R */
-	case USB_ID(0x0763, 0x2080): /* M-Audio Fast Track Ultra */
-		if (strcmp(kctl->id.name, "Effect Duration") == 0) {
-			usb_audio_info(chip,
-				       "set quirk for FTU Effect Duration\n");
-			cval->min = 0x0000;
-			cval->max = 0x7f00;
-			cval->res = 0x0100;
-			break;
-		}
-		if (strcmp(kctl->id.name, "Effect Volume") == 0 ||
-		    strcmp(kctl->id.name, "Effect Feedback Volume") == 0) {
-			usb_audio_info(chip,
-				       "set quirks for FTU Effect Feedback/Volume\n");
-			cval->min = 0x00;
-			cval->max = 0x7f;
-			break;
-		}
-		break;
-
-	case USB_ID(0x0d8c, 0x0103):
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				 "set volume quirk for CM102-A+/102S+\n");
-			cval->min = -256;
-		}
-		break;
-
-	case USB_ID(0x045e, 0x070f): /* MS LifeChat LX-3000 Headset */
-		if (!strcmp(kctl->id.name, "Speaker Playback Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for MS LifeChat LX-3000\n");
-			cval->res = 192;
-		}
-		break;
-
 	case USB_ID(0x0471, 0x0101):
 	case USB_ID(0x0471, 0x0104):
 	case USB_ID(0x0471, 0x0105):
@@ -1249,64 +1319,29 @@ static void volume_control_quirks(struct usb_mixer_elem_info *cval,
 			cval->max = -256;
 		}
 		break;
+	}
+}
 
-	case USB_ID(0x046d, 0x09a4):
-		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for QuickCam E3500\n");
-			cval->min = 6080;
-			cval->max = 8768;
-			cval->res = 192;
-		}
-		break;
-
-	case USB_ID(0x0495, 0x3042): /* ESS Technology Asus USB DAC */
-		if ((strstr(kctl->id.name, "Playback Volume") != NULL) ||
-			strstr(kctl->id.name, "Capture Volume") != NULL) {
-			cval->min >>= 8;
-			cval->max = 0;
-			cval->res = 1;
-		}
-		break;
-
-	case USB_ID(0x0e6f, 0x024a): /* PDP Riffmaster for PS4 */
-	case USB_ID(0x0e6f, 0x0249): /* PDP Riffmaster for PS5 */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for PDP Riffmaster for PS4/PS5\n");
-			cval->min = -2560; /* Mute under it */
-		}
-		break;
+static bool apply_mixer_range_table(struct usb_mixer_elem_info *cval,
+				    struct snd_kcontrol *kctl)
+{
+	struct snd_usb_audio *chip = cval->head.mixer->chip;
+	const struct usb_mixer_range *range;
+	unsigned int i;
 
-	case USB_ID(0x3302, 0x12db): /* MOONDROP Quark2 */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for MOONDROP Quark2\n");
-			cval->min = -14208; /* Mute under it */
-		}
-		break;
-	case USB_ID(0x12d1, 0x3a07): /* Huawei Technologies Co., Ltd. CM-Q3 */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				       "set volume quirk for Huawei Technologies Co., Ltd. CM-Q3\n");
-			cval->min = -11264; /* Mute under it */
-		}
-		break;
-	case USB_ID(0x31b2, 0x0111): /* MOONDROP JU Jiu */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				       "set volume quirk for MOONDROP JU Jiu\n");
-			cval->min = -10880; /* Mute under it */
-		}
-		break;
-	case USB_ID(0x3302, 0x12c5): /* TTGK Technology ECHO-A */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-					"set volume quirk for ECHO-A\n");
-			cval->min = -14464; /* Mute under it */
-		}
-		break;
+	for (i = 0; i < ARRAY_SIZE(mixer_range_quirks); i++) {
+		if (mixer_range_quirks[i].usb_id != chip->usb_id)
+			continue;
+		range = &mixer_range_quirks[i].range;
+		if (!glob_match(range->name, kctl->id.name))
+			continue;
+		set_mixer_range(cval, range);
+		usb_audio_dbg(chip, "%d:%d: %s range quirk: %d/%d/%d\n",
+			      cval->head.id, mixer_ctrl_intf(cval->head.mixer),
+			      kctl->id.name, cval->min, cval->max, cval->res);
+		return true;
 	}
+	return false;
 }
 
 /* forcibly initialize the current mixer value; if GET_CUR fails, set to
@@ -1473,8 +1508,10 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 		cval->initialized = 1;
 	}
 
-	if (kctl)
+	if (kctl) {
 		volume_control_quirks(cval, kctl);
+		apply_mixer_range_table(cval, kctl);
+	}
 
 	/* USB descriptions contain the dB scale in 1/256 dB unit
 	 * while ALSA TLV contains in 1/100 dB unit

-- 
2.56.1

