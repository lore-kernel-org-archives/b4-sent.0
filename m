From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Wed, 09 Dec 2026 12:34:46 +0800
Subject: [PATCH RFC 2/3] ALSA: usb-audio: allow overriding mixer volume
 minima
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sound-rfc-v1-2-da82e842da35@linux.dev>
References: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
In-Reply-To: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796790887; l=5593;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=rN9Wajs3zOnY9vhogFGsPU8z/poq+s7dRI+BuCF3jeo=;
 b=2vAc+qHQmZcfMX9PSRcyd9v4G3y7gwE+nkFCIOP/+KZ9Il5oLOOwSGm62VP+VLZvznYtPFEkw
 EEIhFOEHPQjC8UQixT9VJHN046OQfIg53/YW5Tg62gWZmnPTpp6mq7D
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some USB audio devices mute the output over several volume steps even
though these settings are advertised as part of the valid range. Such
devices need a device-specific range quirk to make the hardware volume
control usable at low levels.

Add a mixer_range module parameter to override the minimum of a Feature
Unit volume control. Match the USB ID, AudioControl interface and unit
ID instead of relying on the device probe order or ALSA control name.
Accept multiple entries so that a single module can handle multiple
controls and devices.

Apply the override after the built-in range quirks and before computing
the dB range. Ignore values outside the reported range or misaligned
with the mixer resolution.

This allows users to test and report corrected ranges without having to
rebuild the driver or disable the hardware mixer altogether.

Assisted-by: Codex:gpt-6.2
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 sound/usb/mixer.c | 114 +++++++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 113 insertions(+), 1 deletion(-)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index 5cb16cf150bf..85effc075073 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -29,8 +29,10 @@
 
 #include <linux/bitops.h>
 #include <linux/init.h>
+#include <linux/kstrtox.h>
 #include <linux/list.h>
 #include <linux/log2.h>
+#include <linux/moduleparam.h>
 #include <linux/slab.h>
 #include <linux/string.h>
 #include <linux/usb.h>
@@ -52,6 +54,71 @@
 
 #define MAX_ID_ELEMS	256
 #define MAX_UNIT_DEPTH	16
+#define MAX_MIXER_RANGES	32
+
+struct usb_mixer_range {
+	u32 usb_id;
+	u8 iface;
+	u8 unit;
+	s16 min;
+};
+
+static struct usb_mixer_range mixer_range[MAX_MIXER_RANGES];
+static unsigned int num_mixer_ranges;
+
+static int param_set_mixer_range(const char *val, const struct kernel_param *kp)
+{
+	struct usb_mixer_range *range = kp->arg;
+	char buf[sizeof("ffff:ffff:255:255:min=-32768\n")];
+	char *p = buf, *field;
+	u16 vid, pid;
+	u8 iface, unit;
+	s16 min;
+
+	if (strscpy(buf, val, sizeof(buf)) < 0)
+		return -EINVAL;
+
+	field = strsep(&p, ":");
+	if (!field || kstrtou16(field, 16, &vid))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (!field || kstrtou16(field, 16, &pid))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (!field || kstrtou8(field, 10, &iface))
+		return -EINVAL;
+	field = strsep(&p, ":");
+	if (!field || kstrtou8(field, 10, &unit) || !unit)
+		return -EINVAL;
+	if (!p || !strstarts(p, "min=") || kstrtos16(p + 4, 10, &min))
+		return -EINVAL;
+
+	range->usb_id = USB_ID(vid, pid);
+	range->iface = iface;
+	range->unit = unit;
+	range->min = min;
+	return 0;
+}
+
+static int param_get_mixer_range(char *buffer, const struct kernel_param *kp)
+{
+	const struct usb_mixer_range *range = kp->arg;
+
+	return scnprintf(buffer, sizeof("ffff:ffff:255:255:min=-32768\n"),
+			 "%04x:%04x:%u:%u:min=%d\n",
+			 USB_ID_VENDOR(range->usb_id), USB_ID_PRODUCT(range->usb_id),
+			 range->iface, range->unit, range->min);
+}
+
+static const struct kernel_param_ops param_ops_mixer_range = {
+	.set = param_set_mixer_range,
+	.get = param_get_mixer_range,
+};
+
+#define param_check_mixer_range(name, p) __param_check(name, p, struct usb_mixer_range)
+
+module_param_array(mixer_range, mixer_range, &num_mixer_ranges, 0444);
+MODULE_PARM_DESC(mixer_range, "Override USB mixer ranges (VID:PID:IFACE:UNIT:min=VALUE)");
 
 struct usb_audio_term {
 	int id;
@@ -1309,6 +1376,46 @@ static void volume_control_quirks(struct usb_mixer_elem_info *cval,
 	}
 }
 
+static void apply_mixer_range_override(struct usb_mixer_elem_info *cval,
+				       struct snd_kcontrol *kctl,
+				       int reported_min, int reported_max)
+{
+	struct usb_mixer_interface *mixer = cval->head.mixer;
+	struct snd_usb_audio *chip = mixer->chip;
+	int max = min(reported_max, cval->max);
+	unsigned int i;
+
+	if (cval->control != UAC_FU_VOLUME || cval->val_type != USB_MIXER_S16)
+		return;
+
+	/* The last matching entry takes precedence. */
+	for (i = num_mixer_ranges; i > 0; i--) {
+		const struct usb_mixer_range *range = &mixer_range[i - 1];
+
+		if (range->usb_id != chip->usb_id ||
+		    range->iface != mixer_ctrl_intf(mixer) ||
+		    range->unit != cval->head.id)
+			continue;
+
+		if (range->min < reported_min || range->min >= max ||
+		    cval->res <= 0 || (range->min - reported_min) % cval->res) {
+			usb_audio_warn(chip,
+				       "%d:%d: ignoring %s minimum override %d (range %d/%d/%d)\n",
+				       cval->head.id, mixer_ctrl_intf(mixer),
+				       kctl->id.name, range->min, reported_min, max,
+				       cval->res);
+			return;
+		}
+
+		usb_audio_info(chip, "%d:%d: overriding %s minimum from %d to %d\n",
+			       cval->head.id, mixer_ctrl_intf(mixer), kctl->id.name,
+			       cval->min, range->min);
+		cval->min = range->min;
+		cval->max_exposed = 0;
+		return;
+	}
+}
+
 /* forcibly initialize the current mixer value; if GET_CUR fails, set to
  * the minimum as default
  */
@@ -1473,8 +1580,13 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 		cval->initialized = 1;
 	}
 
-	if (kctl)
+	if (kctl) {
+		int reported_min = cval->min;
+		int reported_max = cval->max;
+
 		volume_control_quirks(cval, kctl);
+		apply_mixer_range_override(cval, kctl, reported_min, reported_max);
+	}
 
 	/* USB descriptions contain the dB scale in 1/256 dB unit
 	 * while ALSA TLV contains in 1/100 dB unit

-- 
2.56.1

