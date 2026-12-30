From: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
Date: Wed, 30 Dec 2026 02:11:26 -0500
Subject: [PATCH 2/2] ALSA: usb-audio: Filter truncated sample rates on
 ThinkPad TBT3 Dock Gen 2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-lenovo-tbt3-dock-gen2-v1-2-92ace57bc860@gmail.com>
References: <20261230-lenovo-tbt3-dock-gen2-v1-0-92ace57bc860@gmail.com>
In-Reply-To: <20261230-lenovo-tbt3-dock-gen2-v1-0-92ace57bc860@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Yongzhen Ren <yongzhen.ren.0423@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798614688; l=2118;
 i=yongzhen.ren.0423@gmail.com; s=20261228; h=from:subject:message-id;
 bh=so0h38gnxz5zZzEIsNLyUpXqrXWUj9rabkabC5h33tk=;
 b=efzyYSeuojHKGIUtVx1rn7oE/NQlwtA4On1aln6rrDYgEjDWLaAl/98FMN7uPxRuSvmCfFL2H
 MMnjQjMUKWpBDyYbjKCkk+4ThtuJWvI8LkDdUDrgGfyY67rIu5CUJEl
X-Developer-Key: i=yongzhen.ren.0423@gmail.com; a=ed25519;
 pk=CRKAQZmSd7CkvlmfBRdisfFN44IjL3u1USea610e/V8=
X-Endpoint-Received: by B4 Relay for yongzhen.ren.0423@gmail.com/20261228 with auth_id=2031
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Lenovo ThinkPad Thunderbolt 3 Dock Gen 2 (USB audio 17ef:30cf,
"ThinkPad Thunderbolt 3 Dock USB Audio", bcdDevice 0.95) is a Full-Speed
UAC 2.0 device whose Playback Clock 40 UAC2_CS_RANGE lists 8000, 16000,
32000, 44100, 48000, 30464 (0x00007700), and 60928 (0x0000ee00) Hz.
Capture Clock 39 only lists 8000..48000 Hz and is unaffected.

30464 and 60928 are 16-bit truncations of 96000 and 192000 Hz. Playback
endpoint wMaxPacketSize is 384 bytes (Altset 1, 16-bit stereo) and 576
bytes (Altset 2, 24-bit stereo), capping bus payload at 96 kHz, while
hardware testing shows 8000..48000 Hz play cleanly whereas 30464, 60928,
and direct 96000 Hz usbdevfs streaming all output silence. Because ALSA
sees 60928 Hz as the maximum rate, requesting 96000 Hz falls back to
silent 60928 Hz. QUIRK_FLAG_VALIDATE_RATES cannot filter them because
AS_GENERAL bmControls is 0x00 (UAC2_AS_VAL_ALT_SETTINGS not readable).

Filter out 30464 and 60928 in parse_uac2_sample_rate_range() for
17ef:30cf so userspace negotiates working rates up to 48000 Hz, matching
Windows 11 usbaudio2.sys. Verified with a rebuilt snd-usb-audio module
on Linux 7.0.0: stream0 lists only 8000..48000 Hz and 96000 Hz requests
fall back cleanly to audible 48000 Hz.

Cc: stable@vger.kernel.org
Signed-off-by: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
---
 sound/usb/format.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/sound/usb/format.c b/sound/usb/format.c
index e2219aeb9..b34fa6bc4 100644
--- a/sound/usb/format.c
+++ b/sound/usb/format.c
@@ -470,6 +470,15 @@ static int parse_uac2_sample_rate_range(struct snd_usb_audio *chip,
 			    !focusrite_valid_sample_rate(chip, fp, rate))
 				goto skip_rate;
 
+			/*
+			 * Lenovo ThinkPad Thunderbolt 3 Dock Gen 2 USB Audio
+			 * reports 16-bit truncated 96 kHz (30464) and
+			 * 192 kHz (60928) rates that output silence.
+			 */
+			if (chip->usb_id == USB_ID(0x17ef, 0x30cf) &&
+			    (rate == 30464 || rate == 60928))
+				goto skip_rate;
+
 			if (fp->rate_table)
 				fp->rate_table[nr_rates] = rate;
 			nr_rates++;

-- 
2.53.0

