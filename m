From: Etienne Robert <etiennerobert33@gmail.com>
Date: Fri, 11 Dec 2026 17:31:31 +0100
Subject: [PATCH] ALSA: usb-audio: Add fixed input gain range for Audient
 iD14 MkII
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-id14-input-gain-v1-1-88049e593f6c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBBA0avIrDWZVkm4ilhUDcaipFWRiLsrl
 m/x/wWBPFOAJrvA08GBV5cg8wzsbNxEgodkUKgqqbBOlFqw2+IuJsNOFKbUiKNBshpStXka+fy
 Obfc7xH4hu78buO8H2SwuenMAAAA=
X-Change-ID: 20261209-id14-input-gain-3a5400fa0ec4
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797006711; l=2869;
 i=etiennerobert33@gmail.com; s=20261211; h=from:subject:message-id;
 bh=7anRknPx+/SHi0qWBl5H2uWOQ8QkdFb0A6gW12zwXrc=;
 b=vapkGFqom09ZgUtL+bBmEuCNxzrxOKh1XY0A9vLsbLVrJCW0bcFmF9KfIUjKLedtCnjhio5tI
 iDjW9k55e6tBd5g+s8VyVGyu8JxdUhrRl21OySRSvM/sjbvuzVg9vM5
X-Developer-Key: i=etiennerobert33@gmail.com; a=ed25519;
 pk=jIhjlKrHtrU51cZvjkMkEkCn0hfL+dumguTcf653GOE=
X-Endpoint-Received: by B4 Relay for etiennerobert33@gmail.com/20261211 with auth_id=1841
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Audient iD14 MkII (2708:0008) declares a UAC2 Input Gain control on
feature unit 11 for its 10 input channels, but stalls every RANGE
request for it, whatever the channel or wLength. The driver then logs
"cannot get RANGE values for control 11 (id 11)" at probe and on
every later mixer access ("cannot get min/max values" on 6.18), and
leaves the control with the failsafe 0..1 range, which makes it
useless.

The control itself works: GET_CUR and SET_CUR are answered, the value
survives re-enumeration, and it applies a digital gain to the input.
Measured on the noise floor of an unused input, settings from -10 dB
to +12 dB change the level by the set amount within 0.5 dB; above
+12 dB the gain no longer tracks. Audient documents this as a digital
boost of up to +10 dB in its own software.

Add a quirk that supplies the range 0..+10 dB in 1 dB steps for this
control instead of querying the device.

Tested on 6.18.66 with an iD14 MkII: the error is gone, and setting the
control to 5 and 10 with amixer raises the input level by 5.1 and
10.1 dB. On for-next the change is only compile-tested.

The investigation, the raw USB measurements, the patch and this
changelog were produced with Claude Code (Claude Opus 5.5), driven and
reviewed by the submitter.

---
The iD14 MkI (2708:0002) may stall the same request; I only have a MkII
to test, so the quirk is limited to it.
---
 sound/usb/mixer.c | 23 +++++++++++++++++++++++
 1 file changed, 23 insertions(+)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index 38227a0ff..570a36ca4 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -1409,6 +1409,26 @@ static void check_volume_control_res(struct usb_mixer_elem_info *cval,
 	}
 }
 
+/*
+ * Some devices stall the range query of a control that otherwise works.
+ * Returns true after filling in a known range for such a control.
+ */
+static bool get_fixed_range_quirk(struct usb_mixer_elem_info *cval)
+{
+	switch (cval->head.mixer->chip->usb_id) {
+	case USB_ID(0x2708, 0x0008): /* Audient iD14 MkII */
+		/* Digital input boost, documented as up to +10 dB */
+		if (cval->head.id == 11 && cval->control == UAC2_FU_INPUT_GAIN) {
+			cval->min = 0;
+			cval->max = 10 * 256;
+			cval->res = 256;
+			return true;
+		}
+		break;
+	}
+	return false;
+}
+
 /*
  * retrieve the minimum and maximum values for the specified control
  */
@@ -1436,6 +1456,9 @@ static int get_min_max_with_quirks(struct usb_mixer_elem_info *cval,
 				}
 		}
 
+		if (get_fixed_range_quirk(cval))
+			goto no_checks;
+
 		ret = get_ctl_range(cval, (cval->control << 8) | minchn);
 		if (ret < 0)
 			return ret;

---
base-commit: ad0d75422cd55b023025d1ab30000c152a1848ea
change-id: 20261209-id14-input-gain-3a5400fa0ec4

Best regards,
--  
Etienne Robert <etiennerobert33@gmail.com>

