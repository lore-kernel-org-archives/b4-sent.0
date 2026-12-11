From: Etienne Robert <etiennerobert33@gmail.com>
Date: Fri, 11 Dec 2026 17:52:28 +0100
Subject: [PATCH v2] ALSA: usb-audio: Add fixed input gain range for Audient
 iD14 MkII
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-id14-input-gain-v2-1-ff9cd7043a39@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WNQQ6CMBBFr0JmbU2nFAKuuIdhUesAY6SQFoiGc
 HcLunP5kvffXyGQZwpwSVbwtHDgwUVQpwRsZ1xLgu+RQUmVo5JlRNSC3ThPojXsRGoyLWVjJFk
 NcTV6avh1FK/1l8N8e5Cd9sxudBymwb+PywV371dH/KsvKFAUhdQlZWXa5LZqe8PPsx16qLdt+
 wCIxS7YwAAAAA==
X-Change-ID: 20261209-id14-input-gain-3a5400fa0ec4
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Etienne Robert <etiennerobert33@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797007953; l=3076;
 i=etiennerobert33@gmail.com; s=20261211; h=from:subject:message-id;
 bh=9qtJ94D/bBs3O0HzkKN7JIRa60IqNtvjM5qe4659gAQ=;
 b=V6e7M1N+LQD6r5Vpjq9D/qVV9nQfl4vAfyMO459hZRct9UakoFkHZrHBlAdZ++GobC5/j0l5M
 ZPANJ92ZPMjB9zbNqNl0OXae+ITArlFQvz2IXpj7KhiNkIAmWVeLL9j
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

Signed-off-by: Etienne Robert <etiennerobert33@gmail.com>
---
The iD14 MkI (2708:0002) may stall the same request; I only have a MkII
to test, so the quirk is limited to it.
---
Changes in v2:
- Add the missing Signed-off-by.
- Link to v1: https://patch.msgid.link/20261211-id14-input-gain-v1-1-88049e593f6c@gmail.com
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

