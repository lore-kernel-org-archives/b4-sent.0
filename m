From: Zhe Zhang <me@zzlab.ing>
Date: Fri, 01 Jan 2027 21:27:45 +1030
Subject: [PATCH] ALSA: usb-audio: Add native DSD support for Fostex HP-A4BL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-fostex-hp-a4bl-dsd-v1-1-7be6f78524d3@zzlab.ing>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQqDQAxA0atI1gZmRFF6leIiTqJGRGWiIoh37
 7RdvsX/N5hEFYNXdkOUU03XJcHnGYSRlkFQORkKV9TOO4/9artcOG5IZTcjG2PwVBE3TFXDkMI
 tSq/Xb/pu/7ajmyTs3xM8zwfSgvRXdgAAAA==
X-Change-ID: 20270101-fostex-hp-a4bl-dsd-c1a5ad8da58d
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798801093; l=3409;
 i=me@zzlab.ing; s=20270101; h=from:subject:message-id;
 bh=0k5NM+Pt0X3J5HlP9bB9coDYDGQUns2O7jHWu5vU/gY=;
 b=8hH7Gu5iqH5mbcfhLsOVLf+7WO9L1I5fEDQTY0+542wTsERsQT8JfcP15tdosYWlj8gLjatj5
 EXEycYpgehrCL5EbQURN3JSO2/HR95iMICLwvqL0WYg2WU+Ek8B5QyE
X-Developer-Key: i=me@zzlab.ing; a=ed25519;
 pk=e41K5bPv/tz6d7NgjN0+CXo/bVvehYkX1dE9OlsWFgs=
X-Endpoint-Received: by B4 Relay for me@zzlab.ing/20270101 with auth_id=2072
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable native DSD_U32_BE playback on Fostex HP-A4BL (1019:0013) by
restricting native DSD to alternate setting 3 and filtering its
rate table to 88.2/176.4/352.8 kHz, since it shares the UAC2 clock
entity with the PCM/DoP settings. Preserve PCM and DoP on alternate
settings 1 and 2, skip probe-time interface setup, and always
reprogram the clock so same-rate mode switches latch.

Signed-off-by: Zhe Zhang <me@zzlab.ing>
---
Tested on real Fostex HP-A4BL (1019:0013) hardware:
- 7.4.0-rc6 (VM USB passthrough): cold/hot plug enumeration, 17-case
  USB control/payload capture, and 44-transition PCM/DSD/DoP matrix
  all pass.
- Bare-metal Linux listening: PCM (44.1-192 kHz), native DSD
  (DSD64/128/256), and DoP (DSD64/128) playback and panel LED states
  all verified clean.
- Boundary note: during back-to-back zero-gap DoP128 reopen stress
  testing, brief ticks aligned with a transient 0x81 feedback dip
  were observed while 0x01 OUT audio bytes remained bit-exact; normal
  DoP128 playback and mode transitions are unaffected.
---
 sound/usb/format.c | 20 ++++++++++++++++++++
 sound/usb/quirks.c | 12 ++++++++++++
 2 files changed, 32 insertions(+)

diff --git a/sound/usb/format.c b/sound/usb/format.c
index e2219aeb9..91bc56b82 100644
--- a/sound/usb/format.c
+++ b/sound/usb/format.c
@@ -805,6 +805,26 @@ static int parse_audio_format_i(struct snd_usb_audio *chip,
 		return -EINVAL;
 	}
 
+	/* The HP-A4BL shares its clock with the PCM and DoP settings. */
+	if (!ret && chip->usb_id == USB_ID(0x1019, 0x0013) &&
+	    fp->altsetting == 3 && fp->formats == SNDRV_PCM_FMTBIT_DSD_U32_BE) {
+		unsigned int i, n = 0;
+
+		if (!fp->rate_table || (fp->rates & SNDRV_PCM_RATE_CONTINUOUS))
+			return -EINVAL;
+
+		for (i = 0; i < fp->nr_rates; i++) {
+			unsigned int rate = fp->rate_table[i];
+
+			if (rate == 88200 || rate == 176400 || rate == 352800)
+				fp->rate_table[n++] = rate;
+		}
+		fp->nr_rates = n;
+		if (!n)
+			return -EINVAL;
+		set_rate_table_min_max(fp);
+	}
+
 	return ret;
 }
 
diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457..40682df80 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2337,6 +2337,14 @@ u64 snd_usb_interface_dsd_format_quirks(struct snd_usb_audio *chip,
 			return SNDRV_PCM_FMTBIT_DSD_U32_BE;
 		break;
 
+	case USB_ID(0x1019, 0x0013): /* Fostex HP-A4BL */
+		if (fp->protocol == UAC_VERSION_2 && fp->iface == 1 &&
+		    !(fp->endpoint & USB_DIR_IN) && fp->channels == 2 &&
+		    sample_bytes == 4 && fp->fmt_bits == 32 &&
+		    fp->altsetting == 3)
+			return SNDRV_PCM_FMTBIT_DSD_U32_BE;
+		return 0;
+
 	default:
 		break;
 	}
@@ -2707,6 +2715,10 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   QUIRK_FLAG_GENERIC_IMPLICIT_FB),
 	DEVICE_FLG(0x0fd9, 0x00a6, /* Elgato XLR Dock */
 		   QUIRK_FLAG_GENERIC_IMPLICIT_FB),
+	DEVICE_FLG(0x1019, 0x0013, /* Fostex HP-A4BL */
+		   QUIRK_FLAG_ITF_USB_DSD_DAC |
+		   QUIRK_FLAG_SKIP_IFACE_SETUP |
+		   QUIRK_FLAG_ALWAYS_SET_RATE),
 	DEVICE_FLG(0x1038, 0x1294, /* SteelSeries Arctis Pro Wireless */
 		   QUIRK_FLAG_MIXER_PLAYBACK_MIN_MUTE),
 	DEVICE_FLG(0x1101, 0x0003, /* Audioengine D1 */

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20270101-fostex-hp-a4bl-dsd-c1a5ad8da58d

Best regards,
--  
Zhe Zhang <me@zzlab.ing>

