From: Jiatao Shen <qq2524715857@gmail.com>
Date: Sat, 02 Jan 2027 15:34:06 +0800
Subject: [PATCH] ALSA: usb-audio: Add QUIRK_FLAG_GET_SAMPLE_RATE for Razer
 Kraken V4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-kraken-v4-quirk-v1-1-fae39333a64d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IUsXSqxQXOo46DaR1olIQ7
 27U5Vv8v0FkFY7wyjZQXiXKNyTYPAMamzAwSpcMzrjKWOPQa+M54FrgtIh6JCq5KB/PlixBqn7
 Kvfyv47u+HZf2wzSfG9j3A2WJnLVzAAAA
X-Change-ID: 20270102-kraken-v4-quirk-cc5e4538bc1c
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-kernel@vger.kernel.org, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798875245; l=2043;
 i=qq2524715857@gmail.com; s=20270102; h=from:subject:message-id;
 bh=SLWm0YwQXIzSKMZLoLYyDh8uiNaB7ZRq9gsl/LxeDYg=;
 b=ZO1321YuHNFah8eQ9IHIDE/jLHiz2bKUhlulUS5hMfWAeNgnSR5V55nGLKBo2VTvV9GNH3F5K
 V1DNKe7QXQZCvEV6xugESuvq6jSZ3jUoIV9XrA6eaDH4JiJTogw2h/A
X-Developer-Key: i=qq2524715857@gmail.com; a=ed25519;
 pk=/7ob3RBfoU53LRk1SjKeSwtO2sYiPZOTAmyWx6i+rWg=
X-Endpoint-Received: by B4 Relay for qq2524715857@gmail.com/20270102 with auth_id=2090
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Razer Kraken V4 headset in both wired USB mode (1532:056b, "Razer
Kraken V4 USB") and 2.4GHz wireless dongle mode (1532:056c, "Razer
Kraken V4") exposes two UAC1 playback interfaces: Chat (interface 1,
ep 0x01) and Game (interface 4, ep 0x02), plus a mono capture
interface (interface 2, ep 0x81), all with a single fixed 48000 Hz
rate.

On both PIDs, the Game playback endpoint (ep 0x02) advertises the
Sampling Frequency control (bmAttributes = 0x01), accepts SET_CUR for
48000 Hz, but STALLs (-EPIPE) every GET_CUR readback request (bmRequestType
0xa2, bRequest 0x81, wValue 0x0100, wIndex 0x0002), logging:

  usb 1-10.3: 4:1: cannot get freq at ep 0x2
  usb 1-3.3: 4:1: cannot get freq at ep 0x2

Add both PIDs to quirk_flags_table with QUIRK_FLAG_GET_SAMPLE_RATE so
the unsupported sample rate readback is skipped. Verified on both
1532:056b and 1532:056c with usbmon and snd_usb_audio.quirk_flags that
the errors disappear and playback/capture work normally.

Cc: stable@vger.kernel.org
Signed-off-by: Jiatao Shen <qq2524715857@gmail.com>
---
 sound/usb/quirks.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457..33aa207e6 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2741,6 +2741,10 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   0), /* Doesn't have the vendor quirk which would otherwise apply */
 	DEVICE_FLG(0x1532, 0x055e, /* Razer Nommo V2 X */
 		   QUIRK_FLAG_MIXER_PLAYBACK_MIN_MUTE),
+	DEVICE_FLG(0x1532, 0x056b, /* Razer Kraken V4 USB */
+		   QUIRK_FLAG_GET_SAMPLE_RATE),
+	DEVICE_FLG(0x1532, 0x056c, /* Razer Kraken V4 */
+		   QUIRK_FLAG_GET_SAMPLE_RATE),
 	DEVICE_FLG(0x1532, 0x0e06, /* Razer Kiyo X */
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
 	DEVICE_FLG(0x154e, 0x1002, /* Denon DCD-1500RE */

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20270102-kraken-v4-quirk-cc5e4538bc1c

Best regards,
--  
Jiatao Shen <qq2524715857@gmail.com>

