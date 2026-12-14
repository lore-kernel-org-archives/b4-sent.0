From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Mon, 14 Dec 2026 11:37:32 +0800
Subject: [PATCH v4 2/4] ALSA: usb-audio: move fixed mixer range quirks into
 a table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-sound-rfc-v4-2-80db4d88122d@linux.dev>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797219453; l=17479;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=SKv9HJgJt7wp4jVwdkeo16eAGtPmD/fntLsVZfhjIzA=;
 b=n9vHUphuo5R5RrY4O0v+u2jBEsgUmp7dDFVTL221q2t58CvXJqfN/oAeY769Or371GFHOORN+
 iuUwNnIlormDSeymsSFZX09kCrWN7zFL7JO4SgzTbbCaFBaOdDlpbmF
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

Keep quirks that depend on the reported value and the microphone
resolution quirk flags in the special range quirk function, and apply
these before looking up the static table. The ESS Technology Asus USB
DAC quirk still derives the minimum from the device-reported value.

Keep the device-specific table and the remaining special range quirks
in quirk/mixers/range.c, separate from the generic mixer code.

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/Kconfig              |   1 +
 sound/usb/Makefile             |   1 +
 sound/usb/mixer.c              | 183 ++++++----------------------------------
 sound/usb/mixer.h              |  13 +++
 sound/usb/mixer_quirks.h       |   6 ++
 sound/usb/quirk/mixers/range.c | 186 +++++++++++++++++++++++++++++++++++++++++
 6 files changed, 233 insertions(+), 157 deletions(-)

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
diff --git a/sound/usb/Makefile b/sound/usb/Makefile
index 2e842dcc73de..2edbd6b467b9 100644
--- a/sound/usb/Makefile
+++ b/sound/usb/Makefile
@@ -20,6 +20,7 @@ snd-usb-audio-y := 	card.o \
 			pcm.o \
 			power.o \
 			proc.o \
+			quirk/mixers/range.o \
 			quirks.o \
 			stream.o \
 			validate.o
diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index cbc91746c619..716b7f183e08 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -1148,165 +1148,32 @@ void snd_usb_mixer_elem_free(struct snd_kcontrol *kctl)
  * interface to ALSA control for feature/mixer units
  */
 
-/* volume control quirks */
-static void volume_control_quirks(struct usb_mixer_elem_info *cval,
-				  struct snd_kcontrol *kctl)
+static void set_mixer_range(struct usb_mixer_elem_info *cval,
+			    const struct usb_mixer_range *range)
 {
-	struct snd_usb_audio *chip = cval->head.mixer->chip;
-
-	if (chip->quirk_flags & QUIRK_FLAG_MIC_RES_384) {
-		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
-			usb_audio_info(chip,
-				"set resolution quirk: cval->res = 384\n");
-			cval->res = 384;
-		}
-	} else if (chip->quirk_flags & QUIRK_FLAG_MIC_RES_16) {
-		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
-			usb_audio_info(chip,
-				"set resolution quirk: cval->res = 16\n");
-			cval->res = 16;
-		}
-	}
-
-	switch (chip->usb_id) {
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
-	case USB_ID(0x0471, 0x0101):
-	case USB_ID(0x0471, 0x0104):
-	case USB_ID(0x0471, 0x0105):
-	case USB_ID(0x0672, 0x1041):
-	/* quirk for UDA1321/N101.
-	 * note that detection between firmware 2.1.1.7 (N101)
-	 * and later 2.1.1.21 is not very clear from datasheets.
-	 * I hope that the min value is -15360 for newer firmware --jk
-	 */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume") &&
-		    cval->min == -15616) {
-			usb_audio_info(chip,
-				 "set volume quirk for UDA1321/N101 chip\n");
-			cval->max = -256;
-		}
-		break;
-
-	case USB_ID(0x046d, 0x09a4):
-		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for QuickCam E3500\n");
-			cval->min = 6080;
-			cval->max = 8768;
-			cval->res = 192;
-		}
-		break;
+	if (range->flags & USB_MIXER_RANGE_MIN)
+		cval->min = range->min;
+	if (range->flags & USB_MIXER_RANGE_MAX)
+		cval->max = range->max;
+	if (range->flags & USB_MIXER_RANGE_RES)
+		cval->res = range->res;
+}
 
-	case USB_ID(0x0495, 0x3042): /* ESS Technology Asus USB DAC */
-		if ((strstr(kctl->id.name, "Playback Volume") != NULL) ||
-			strstr(kctl->id.name, "Capture Volume") != NULL) {
-			cval->min >>= 8;
-			cval->max = 0;
-			cval->res = 1;
-		}
-		break;
+static bool apply_mixer_range_table(struct usb_mixer_elem_info *cval,
+				    struct snd_kcontrol *kctl)
+{
+	struct snd_usb_audio *chip = cval->head.mixer->chip;
+	const struct usb_mixer_range *range;
 
-	case USB_ID(0x0e6f, 0x024a): /* PDP Riffmaster for PS4 */
-	case USB_ID(0x0e6f, 0x0249): /* PDP Riffmaster for PS5 */
-		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
-			usb_audio_info(chip,
-				"set volume quirk for PDP Riffmaster for PS4/PS5\n");
-			cval->min = -2560; /* Mute under it */
-		}
-		break;
+	range = snd_usb_mixer_lookup_range_quirk(cval, kctl);
+	if (!range)
+		return false;
 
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
-	}
+	set_mixer_range(cval, range);
+	usb_audio_dbg(chip, "%d:%d: %s range quirk: %d/%d/%d\n",
+		      cval->head.id, mixer_ctrl_intf(cval->head.mixer),
+		      kctl->id.name, cval->min, cval->max, cval->res);
+	return true;
 }
 
 /* forcibly initialize the current mixer value; if GET_CUR fails, set to
@@ -1473,8 +1340,10 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 		cval->initialized = 1;
 	}
 
-	if (kctl)
-		volume_control_quirks(cval, kctl);
+	if (kctl) {
+		snd_usb_mixer_apply_special_range_quirks(cval, kctl);
+		apply_mixer_range_table(cval, kctl);
+	}
 
 	/* USB descriptions contain the dB scale in 1/256 dB unit
 	 * while ALSA TLV contains in 1/100 dB unit
diff --git a/sound/usb/mixer.h b/sound/usb/mixer.h
index c40f832852be..632589a56db2 100644
--- a/sound/usb/mixer.h
+++ b/sound/usb/mixer.h
@@ -2,10 +2,23 @@
 #ifndef __USBMIXER_H
 #define __USBMIXER_H
 
+#include <linux/bits.h>
 #include <sound/info.h>
 
 struct media_mixer_ctl;
 
+enum {
+	USB_MIXER_RANGE_MIN = BIT(0),
+	USB_MIXER_RANGE_MAX = BIT(1),
+	USB_MIXER_RANGE_RES = BIT(2),
+};
+
+struct usb_mixer_range {
+	const char *name;	/* ALSA control name pattern */
+	unsigned int flags;
+	int min, max, res;
+};
+
 struct usbmix_connector_map {
 	u8 id;
 	u8 delegated_id;
diff --git a/sound/usb/mixer_quirks.h b/sound/usb/mixer_quirks.h
index 4ba01ba3fe8b..aaf563f0290a 100644
--- a/sound/usb/mixer_quirks.h
+++ b/sound/usb/mixer_quirks.h
@@ -14,6 +14,12 @@ void snd_usb_mixer_fu_apply_quirk(struct usb_mixer_interface *mixer,
 				  struct usb_mixer_elem_info *cval, int unitid,
 				  struct snd_kcontrol *kctl);
 
+void snd_usb_mixer_apply_special_range_quirks(struct usb_mixer_elem_info *cval,
+					      struct snd_kcontrol *kctl);
+const struct usb_mixer_range *
+snd_usb_mixer_lookup_range_quirk(struct usb_mixer_elem_info *cval,
+				 struct snd_kcontrol *kctl);
+
 void snd_usb_mixer_resume_quirk(struct usb_mixer_interface *mixer);
 
 #endif /* SND_USB_MIXER_QUIRKS_H */
diff --git a/sound/usb/quirk/mixers/range.c b/sound/usb/quirk/mixers/range.c
new file mode 100644
index 000000000000..ec94dd6bbd87
--- /dev/null
+++ b/sound/usb/quirk/mixers/range.c
@@ -0,0 +1,186 @@
+// SPDX-License-Identifier: GPL-2.0-or-later
+/*
+ * USB audio mixer range quirks
+ *
+ * Copyright (c) 2002 by Takashi Iwai <tiwai@suse.de>
+ */
+
+#include <linux/glob.h>
+#include <linux/string.h>
+#include <linux/usb.h>
+
+#include <sound/core.h>
+#include <sound/control.h>
+
+#include "../../usbaudio.h"
+#include "../../mixer.h"
+#include "../../mixer_quirks.h"
+
+#define USB_MIXER_RANGE_ALL (USB_MIXER_RANGE_MIN | USB_MIXER_RANGE_MAX | USB_MIXER_RANGE_RES)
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
+/* Apply special range quirks before the table-driven ones. */
+void snd_usb_mixer_apply_special_range_quirks(struct usb_mixer_elem_info *cval,
+					      struct snd_kcontrol *kctl)
+{
+	struct snd_usb_audio *chip = cval->head.mixer->chip;
+
+	if (chip->quirk_flags & QUIRK_FLAG_MIC_RES_384) {
+		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
+			usb_audio_info(chip,
+				"set resolution quirk: cval->res = 384\n");
+			cval->res = 384;
+		}
+	} else if (chip->quirk_flags & QUIRK_FLAG_MIC_RES_16) {
+		if (!strcmp(kctl->id.name, "Mic Capture Volume")) {
+			usb_audio_info(chip,
+				"set resolution quirk: cval->res = 16\n");
+			cval->res = 16;
+		}
+	}
+
+	switch (chip->usb_id) {
+	case USB_ID(0x0471, 0x0101):
+	case USB_ID(0x0471, 0x0104):
+	case USB_ID(0x0471, 0x0105):
+	case USB_ID(0x0672, 0x1041):
+	/* quirk for UDA1321/N101.
+	 * note that detection between firmware 2.1.1.7 (N101)
+	 * and later 2.1.1.21 is not very clear from datasheets.
+	 * I hope that the min value is -15360 for newer firmware --jk
+	 */
+		if (!strcmp(kctl->id.name, "PCM Playback Volume") &&
+		    cval->min == -15616) {
+			usb_audio_info(chip,
+				 "set volume quirk for UDA1321/N101 chip\n");
+			cval->max = -256;
+		}
+		break;
+	case USB_ID(0x0495, 0x3042): /* ESS Technology Asus USB DAC */
+		if (strstr(kctl->id.name, "Playback Volume") ||
+		    strstr(kctl->id.name, "Capture Volume")) {
+			cval->min >>= 8;
+			cval->max = 0;
+			cval->res = 1;
+		}
+		break;
+	}
+}
+
+const struct usb_mixer_range *
+snd_usb_mixer_lookup_range_quirk(struct usb_mixer_elem_info *cval,
+				 struct snd_kcontrol *kctl)
+{
+	struct snd_usb_audio *chip = cval->head.mixer->chip;
+	const struct usb_mixer_range *range;
+	unsigned int i;
+
+	for (i = 0; i < ARRAY_SIZE(mixer_range_quirks); i++) {
+		if (mixer_range_quirks[i].usb_id != chip->usb_id)
+			continue;
+		range = &mixer_range_quirks[i].range;
+		if (glob_match(range->name, kctl->id.name))
+			return range;
+	}
+	return NULL;
+}

-- 
2.56.1

