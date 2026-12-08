From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Tue, 08 Dec 2026 14:51:49 +0800
Subject: [PATCH] ALSA: usb-audio: apply quirk for TTGK Technology ECHO-A
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-sound-v1-1-07249d6ccc40@linux.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3eL80rwUXTMz05Q0S0tLc2NjEyWg2oKi1LTMCrA50bEQfnFpUlZ
 qcglIs1JtLQBpzwTPaQAAAA==
X-Change-ID: 20261208-sound-665df9997334
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Kagura <me@mail.kagurach.uk>, 
 stable@vger.kernel.org, Cryolitia PukNgae <cryolitia.pukngae@linux.dev>, 
 zhanjun@uniontech.com, kernel@uniontech.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796712719; l=2257;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=jQIdmbWnyfYh6ALz9JD9dWG/8wueCtYEfgSKgLUz18I=;
 b=atDQZq1c3mEx0ih7dMZ+t2Ax8NInIjghHHohZzzxev+e0utLXJa+mJPGIq4BoOPfETwoxvZxp
 wtWE3PqLDyZCbHYDRY8tMxiC5rucSWmpKDKIyoSMDw3U5oPYglpy6Ar
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

It(ID 3302:12c5 ECHO-A) reports a MIN value -15360 for volume control, but
will mute when setting it less than -14464.

Thanks to my girlfriend Kagura for reporting this issue.

Cc: Kagura <me@mail.kagurach.uk>
Cc: stable@vger.kernel.org
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
I suspect this issue is much more widespread than the number of
existing kernel quirks suggests. Many affected users probably just
look for workarounds on forums or IRC, rather than investigating the
underlying hardware behavior and reporting it to the kernel developers.

The ArchWiki [1] even documents this symptom and recommends bypassing
hardware volume control entirely. Interestingly, the device reported
in the referenced PipeWire issue [2] (0d8c:0012) is now covered by
QUIRK_FLAG_MIXER_PLAYBACK_MIN_MUTE.

Would it make sense to introduce a per-device module parameter to
override the minimum playback volume, similar to the existing
quirk_flags parameter?

This would allow users to verify the correct minimum volume without
rebuilding the kernel, and give us a more appropriate workaround to
recommend to downstream users instead of disabling hardware volume
control altogether.

[1] https://wiki.archlinux.org/title/PipeWire/Troubleshooting#No_sound_from_USB_DAC_until_30%_volume
[2] https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/1117

Cc: zhanjun@uniontech.com
Cc: kernel@uniontech.com
---
 sound/usb/mixer.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/sound/usb/mixer.c b/sound/usb/mixer.c
index 7512df1c964b..696991ee1934 100644
--- a/sound/usb/mixer.c
+++ b/sound/usb/mixer.c
@@ -1292,6 +1292,13 @@ static void volume_control_quirks(struct usb_mixer_elem_info *cval,
 			cval->min = -10880; /* Mute under it */
 		}
 		break;
+	case USB_ID(0x3302, 0x12c5): /* TTGK Technology ECHO-A */
+		if (!strcmp(kctl->id.name, "PCM Playback Volume")) {
+			usb_audio_info(chip,
+					"set volume quirk for ECHO-A\n");
+			cval->min = -14464; /* Mute under it */
+		}
+		break;
 	}
 }
 

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261208-sound-665df9997334

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

