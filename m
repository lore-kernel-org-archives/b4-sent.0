From: Joshua Warren <joshua.s.warren@gmail.com>
Date: Sat, 19 Dec 2026 19:47:20 -0600
Subject: [PATCH] ALSA: usb-audio: add a quirk for the Apple Studio Display
 USB microphone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-alsa-studio-display-mic-quirk-v1-1-6641beea0f7e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKczJ2sC/yXMOw7CMAwA0KtUnrFUB7UCroIYnMSAofQTNwhU9
 e4EGN/yFjBJKgaHaoEkTzUd+gLaVBCu3F8ENRaDq11LjvbInTHanKMOGNXGjt/40IBT1nRHT7u
 WXd00W/JQjjHJWV+//3j627K/SZi/KazrB80NBvOBAAAA
X-Change-ID: 20261219-alsa-studio-display-mic-quirk-b186a205531b
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Joshua Warren <joshua.s.warren@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797731240; l=1863;
 i=joshua.s.warren@gmail.com; s=20261219; h=from:subject:message-id;
 bh=3hWk34Kbd+t1QMExqbDUYL5dJBaWoQKg7EGcbnVcD4A=;
 b=w4vuYHboXo5G0U7I+Pzw1ZJa739PgD08DygEPzzC0GkxLCFtLIhwvtVcnyNKlnc2+SaZL03oi
 VhK+GKLH8ZWDR9kkBH+yLZYlSobKkUUK23N8zk0WZjdMK1faN1HWZM4
X-Developer-Key: i=joshua.s.warren@gmail.com; a=ed25519;
 pk=gWXk6dgJENx57crDiv+dwLFKB9yZU9q6+oi/N54jOuo=
X-Endpoint-Received: by B4 Relay for joshua.s.warren@gmail.com/20261219 with auth_id=1933
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Apple Studio Display USB microphone (05ac:1114, interface 3, S24_3LE
mono) stalls on the second ALSA capture open after the stream has been
suspended or paused by the desktop audio server: the capture opens
cleanly but delivers zero frames (hw_ptr stuck at 0, reads return only
the 44-byte WAV header) until the USB device is re-plugged. The device
keeps its previous alternate-setting state across the suspend cycle and
does not re-arm the capture endpoint on the next open.

Select the interface before the rest of the endpoint setup on every
open (QUIRK_FLAG_SET_IFACE_FIRST), and keep the device out of runtime
autosuspend (QUIRK_FLAG_DISABLE_AUTOSUSPEND) so the desktop idle pause
cannot put it into the state that loses the endpoint.

Selection is by the USB device ID, so the entry applies on any host the
display is attached to and to every function the device exposes.

Signed-off-by: Joshua Warren <joshua.s.warren@gmail.com>
---
 sound/usb/quirks.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457e7f..fe86085d1039 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2604,6 +2604,8 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
 	DEVICE_FLG(0x05a7, 0x1020, /* Bose Companion 5 */
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
+	DEVICE_FLG(0x05ac, 0x1114, /* Apple Studio Display microphone */
+		   QUIRK_FLAG_SET_IFACE_FIRST | QUIRK_FLAG_DISABLE_AUTOSUSPEND),
 	DEVICE_FLG(0x05e1, 0x0408, /* Syntek STK1160 */
 		   QUIRK_FLAG_ALIGN_TRANSFER),
 	DEVICE_FLG(0x05e1, 0x0480, /* Hauppauge Woodbury */

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261219-alsa-studio-display-mic-quirk-b186a205531b

Best regards,
--  
Joshua Warren <joshua.s.warren@gmail.com>

