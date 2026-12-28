From: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
Date: Mon, 28 Dec 2026 17:38:05 -0500
Subject: [PATCH] ALSA: usb-audio: Add min_mute quirk for Bose QC 2 HP (USB)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-bose-qc2-min-mute-v1-1-130b3e4a1f7d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQ5AMBBA4avIrE1SEz+Nq4gFYzALRYtIxN01l
 t/ivQeCeJUAdfKAl0uDri4iSxPguXOToA7RQIbKjMhivwbBnQkXdbich6DhwuZiuLJsIHabl1H
 v/9m07/sB9NnLRWMAAAA=
X-Change-ID: 20261228-bose-qc2-min-mute-0c584e0c78c0
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Yongzhen Ren <yongzhen.ren.0423@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798497486; l=1669;
 i=yongzhen.ren.0423@gmail.com; s=20261228; h=from:subject:message-id;
 bh=oSwYEupLJwKOtvATJ27dM+v/ZhJxmfcl0/0zYHbsHA4=;
 b=SaRf4nxqiW6uxT6k1meEKGjgBYJUzhcwQV2wv68wxYMbYDcIaz7nUximZ5mAdt6GHXR6inBVo
 OFBB2lNA72VAXj4ujm8QBpQcXeDUz5kbROwD239Rpc+rlkzbj604hLf
X-Developer-Key: i=yongzhen.ren.0423@gmail.com; a=ed25519;
 pk=CRKAQZmSd7CkvlmfBRdisfFN44IjL3u1USea610e/V8=
X-Endpoint-Received: by B4 Relay for yongzhen.ren.0423@gmail.com/20261228 with auth_id=2031
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bose QuietComfort Headphones (2nd Gen) in USB audio mode (05a7:4083,
"Bose QC 2 HP (USB)") expose a 16-step PCM Playback Volume control
(0..15, -45.00 dB to 0.00 dB) without a mute TLV flag. In the headset
firmware, however, step 0 (-45.00 dB) actually mutes audio completely,
causing PipeWire/PulseAudio to cut off all sound at 17% system volume
and below.

Add QUIRK_FLAG_MIXER_PLAYBACK_MIN_MUTE for 05a7:4083 so ALSA exposes
dBminmaxmute and userspace keeps hardware playback volume at step 1 for
low non-zero volume levels.

Tested with snd_usb_audio.quirk_flags=05a7:4083:MIXER_PLAYBACK_MIN_MUTE,
confirming TLV changes to dBminmaxmute-min=-45.00dB,max=0.00dB and
low-volume playback works smoothly down to 1%.

Cc: stable@vger.kernel.org
Signed-off-by: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
---
 sound/usb/quirks.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457..76d2063fa 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2604,6 +2604,8 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
 	DEVICE_FLG(0x05a7, 0x1020, /* Bose Companion 5 */
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
+	DEVICE_FLG(0x05a7, 0x4083, /* Bose QC 2 HP (USB) */
+		   QUIRK_FLAG_MIXER_PLAYBACK_MIN_MUTE),
 	DEVICE_FLG(0x05e1, 0x0408, /* Syntek STK1160 */
 		   QUIRK_FLAG_ALIGN_TRANSFER),
 	DEVICE_FLG(0x05e1, 0x0480, /* Hauppauge Woodbury */

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261228-bose-qc2-min-mute-0c584e0c78c0

Best regards,
-- 
Yongzhen Ren <yongzhen.ren.0423@gmail.com>

