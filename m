From: Wedge009 <wedge009@wedge009.net>
Date: Sun, 13 Dec 2026 20:09:25 +1100
Subject: [PATCH] ALSA: usb-audio: Add capture selector quirk for ASUS Xonar
 U7 MKII
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-xonar-u7mkii-v1-1-9a59c2654bd8@wedge009.net>
X-B4-Tracking: v=1; b=H4sIAMVgHmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3Yr8vMQi3VLz3OzMTF0D89RkI5MUy0TTNAMloJaCotS0zAqwcdG
 xtbUAQAvbnV4AAAA=
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Wedge009 <wedge009@wedge009.net>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5270; i=wedge009@wedge009.net;
 h=from:subject:message-id; bh=CM7caG1nsa/sdHgZaU4SWR+bgIYQ4rPdEzf3vilohJA=;
 b=owEBbQKS/ZANAwAKAdiI4ql4YxMRAcsmYgBrHmDSl4l6DuQdSBAvTzp+deP9lngjwycZ644XZ
 qAddL5DTr6JAjMEAAEKAB0WIQQ7S9h56E47GAAB3JvYiOKpeGMTEQUCax5g0gAKCRDYiOKpeGMT
 EfTyEAC84cVqcrf2hjzBK+3kG3D/R4f0xBDhXWai26NclbPc3K3Ky2HIlnJe2D0NWXkxEixCXhE
 OQqjXd0keVk+yUrQ6oWd9ic6qRQ9Q6sqXEJGSgXeXQrZ3oPKoL2lnLi5kQ+AZOakjUPGwGWnAN2
 FPbaGc7lJtzwppYj9lD1+1ZrPFcc4lnGPZVm2jo4533R76/V0i9Bcgwh2FUarnuqIku0VxHRpK5
 LXvsUe6NrcjuqlsPWQ1C5PHQoeOKTnzE+p3Zw6iaMWmB816S8u6ofeWW77v/QFTPdOr549qIPLy
 L3dC1LsDLdyJBC+kpOpA2K/7zHt4LapJoNBlZh+GHH8K46yvEBGQJz5PQ/etCs2qsLUkmIEfzj/
 HaNhCa4IAF69h/MgxtxRbyNSfppov0AOoP6V/jk0f4xoOHat0mlx8M/SOEMmBAt2fa9axDndFks
 1wg/y3lkCTMdC9jTQ9QWpHjJSv5iyHrDUqHMd5soXTelKUudzqDiKD1zH9EdWoV4PS/OjRRGIIm
 fBBMHn5wiotuW2Bdemzv/XR5zrTgcMsBK3oRznzfM9LJUg0a7I11saKbP+ZhV7Dgro6+SNCXCy5
 icNK/6B2b7nW7/LhPbtD0xg3ULXnpWokiLObAAhKXpv2dNsqgFlQTDrx7JUcIaLft4DPmVnNlxO
 28BBKHo59TakISQ==
X-Developer-Key: i=wedge009@wedge009.net; a=openpgp;
 fpr=3B4BD879E84E3B180001DC9BD888E2A978631311
X-Endpoint-Received: by B4 Relay for wedge009@wedge009.net/default with auth_id=1860
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After power-up the ASUS Xonar U7 MKII (0b05:183c) records silence from
its microphone input, even though the "PCM Capture Source" selector
(UAC2 Selector Unit 20) reports "Mic" via GET_CUR. The device only
starts routing the microphone once it receives an explicit SET_CUR on
the selector.

mixer_ctl_selector_put() skips SET_CUR when the requested value equals
the value read back with GET_CUR, so restoring "Mic" (alsactl restore,
or a sound server selecting the mic port) never reaches the device, and
capture stays silent until the user switches the input to "Line" and
back. The device keeps its state until it loses power, so the problem
shows up after a cold boot, after replugging the device, and on boards
that cut USB power during a warm reboot.

Work around it by reading the current selector value and writing the
other input followed by the original one, both when the mixer is
created and on resume.

Tested on Ubuntu 26.04 with kernel 7.0.0-48 (7.0.14). Without the patch,
a 4-second recording made straight after replugging the device peaks at
-75 dBFS while speaking (silence). After "amixer cset name='PCM Capture
Source' Line" followed by "... Mic" it peaks at about -22 dBFS. With the
patch, capture works straight after cold boots with no manual switching.
It also works after an S3 suspend/resume in which the xHCI controller
lost power ("root hub lost power or was reset") and the device was reset.

The problem was diagnosed, and this patch and change log drafted, with
the help of a LLM coding assistant (Claude Opus 5.5). I reviewed the
code and did all of the hardware testing.

Cc: stable@vger.kernel.org
Signed-off-by: Wedge009 <wedge009@wedge009.net>
---
This addresses a long-standing bug I've had with the Xonar U7 series.
I believe the MkI has the same problem - and solution - but I no longer
have a reliably functional unit to test that with, or confirm the USB ID
and selector layout.

This is my first attempt at submitting a Linux kernel patch. Please be
gentle.
---
 sound/usb/mixer_quirks.c | 55 ++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 55 insertions(+)

diff --git a/sound/usb/mixer_quirks.c b/sound/usb/mixer_quirks.c
index 6ab868182..70f9ef425 100644
--- a/sound/usb/mixer_quirks.c
+++ b/sound/usb/mixer_quirks.c
@@ -5205,6 +5205,55 @@ static int snd_gsx1000_controls_create(struct usb_mixer_interface *mixer)
 	return 0;
 }
 
+/*
+ * ASUS Xonar U7 MKII
+ *
+ * After power-up the capture source selector (UAC2 Selector Unit 20)
+ * reports "Mic" via GET_CUR, but the device doesn't route the microphone
+ * until it receives an explicit SET_CUR on the selector.  Since
+ * mixer_ctl_selector_put() skips the write when the requested value
+ * equals GET_CUR, restoring "Mic" (eg alsactl restore) is a no-op and
+ * capture stays silent.  Switching to the other input and back works
+ * around it, so do that at init and after resume.
+ */
+#define XONAR_U7MKII_SELECTOR_ID	20
+
+static int snd_xonar_u7mkii_set_selector(struct usb_mixer_interface *mixer,
+					 u8 val)
+{
+	struct snd_usb_audio *chip = mixer->chip;
+
+	return snd_usb_ctl_msg(chip->dev, usb_sndctrlpipe(chip->dev, 0),
+			       UAC2_CS_CUR,
+			       USB_RECIP_INTERFACE | USB_TYPE_CLASS | USB_DIR_OUT,
+			       UAC2_SU_SELECTOR << 8,
+			       snd_usb_ctrl_intf(mixer->hostif) |
+			       (XONAR_U7MKII_SELECTOR_ID << 8),
+			       &val, sizeof(val));
+}
+
+static int snd_xonar_u7mkii_init(struct usb_mixer_interface *mixer)
+{
+	struct snd_usb_audio *chip = mixer->chip;
+	u8 cur = 1;	/* 1 = Mic, 2 = Line */
+	int err;
+
+	err = snd_usb_ctl_msg(chip->dev, usb_rcvctrlpipe(chip->dev, 0),
+			      UAC2_CS_CUR,
+			      USB_RECIP_INTERFACE | USB_TYPE_CLASS | USB_DIR_IN,
+			      UAC2_SU_SELECTOR << 8,
+			      snd_usb_ctrl_intf(mixer->hostif) |
+			      (XONAR_U7MKII_SELECTOR_ID << 8),
+			      &cur, sizeof(cur));
+	if (err < 0 || (cur != 1 && cur != 2))
+		cur = 1;
+
+	err = snd_xonar_u7mkii_set_selector(mixer, cur == 1 ? 2 : 1);
+	if (err < 0)
+		return err;
+	return snd_xonar_u7mkii_set_selector(mixer, cur);
+}
+
 int snd_usb_mixer_apply_create_quirk(struct usb_mixer_interface *mixer)
 {
 	int err = 0;
@@ -5350,6 +5399,9 @@ int snd_usb_mixer_apply_create_quirk(struct usb_mixer_interface *mixer)
 	case USB_ID(0x0bda, 0x402e): /* Dell WD19 dock */
 		err = dell_dock_mixer_create(mixer);
 		break;
+	case USB_ID(0x0b05, 0x183c): /* ASUS Xonar U7 MKII */
+		err = snd_xonar_u7mkii_init(mixer);
+		break;
 
 	case USB_ID(0x26ce, 0x0a0b): /* ASRock X870E Taichi (Lite) */
 		err = taichi_es9219_controls_create(mixer);
@@ -5424,6 +5476,9 @@ void snd_usb_mixer_resume_quirk(struct usb_mixer_interface *mixer)
 	case USB_ID(0x0bda, 0x4014): /* Dell WD15 dock */
 		dell_dock_mixer_init(mixer);
 		break;
+	case USB_ID(0x0b05, 0x183c): /* ASUS Xonar U7 MKII */
+		snd_xonar_u7mkii_init(mixer);
+		break;
 	case USB_ID(0x040b, 0x0897): /* Weltrend XiiSound (Redragon H878) */
 		snd_xiisound_init_fu_pins(mixer);
 		break;

---
base-commit: 443056e0eb0c52be46f7a54fc0e436d6cbbde09a
change-id: 20261213-xonar-u7mkii-07ec24d9a5f0

Best regards,
-- 
Wedge009 <wedge009@wedge009.net>

