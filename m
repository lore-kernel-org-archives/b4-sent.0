From: =?utf-8?q?Petr_Mr=C3=A1zek?= <peterix@gmail.com>
Date: Thu, 17 Dec 2026 03:35:27 +0100
Subject: [PATCH] ALSA: usb-audio: Add skip_iface_setup quirk for Steinberg
 UR44
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-ur44-skip-iface-setup-v1-1-a7c71b9972c8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDuQjKmKVyld2HSio2BDxpSCe
 PemdvkW/++gnIQV+mqHxG9Rea0F9lKBn4Z1ZJRnMZChxpJtMSfnUBeJKGHwjMpbjlib7lpTcKY
 NBKWNiYN8zu/t/rfmx8x++83gOL5uwVwleQAAAA==
X-Change-ID: 20261217-ur44-skip-iface-setup-308532f407f2
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, 
 =?utf-8?q?Petr_Mr=C3=A1zek?= <peterix@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797474936; l=1370;
 i=peterix@gmail.com; s=20261217; h=from:subject:message-id;
 bh=LxUOWRA1F/uTQO+f2hCRUKxqfYe5qix5X64DlkbuiUk=;
 b=J1ftYD25ig3gPb3+8z9tYWBR5Vf+xcqrjRjybQ1gmYVU9trllK52wq/vskRjCFR/WaYDwhovA
 OJI6fH3J8c+Ca+tQLqyM24jDdvkoOfzHp90KZRmMy19haDVswKqzrDf
X-Developer-Key: i=peterix@gmail.com; a=ed25519;
 pk=nRUOushjCpAXXE75SNKNYvp9AEEWNVMEz8qDyfNbi0U=
X-Endpoint-Received: by B4 Relay for peterix@gmail.com/20261217 with auth_id=1904
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

During probe, __snd_usb_parse_audio_interface() initializes
altsetting 3 at 192 kHz. The UR44 firmware disables and resets
DSP effects whenever the sample rate exceeds 96 kHz.

Adding QUIRK_FLAG_SKIP_IFACE_SETUP avoids the probe-time
192 kHz switch and preserves DSP effects, while playback
and capture initialize normally at stream-open time.

The device is only affected in its non-CC mode (0499:150e)
In CC-mode (0499:1704), the issue is not there.

Signed-off-by: Petr Mrázek <peterix@gmail.com>
---
 sound/usb/quirks.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index af0b18897..c6dbe5457 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2576,6 +2576,8 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   QUIRK_FLAG_GENERIC_IMPLICIT_FB),
 	DEVICE_FLG(0x0499, 0x1509, /* Steinberg UR22 */
 		   QUIRK_FLAG_GENERIC_IMPLICIT_FB),
+	DEVICE_FLG(0x0499, 0x150e, /* Steinberg UR44 */
+		   QUIRK_FLAG_SKIP_IFACE_SETUP),
 	DEVICE_FLG(0x0499, 0x1516, /* Yamaha ZG02 */
 		   QUIRK_FLAG_GENERIC_IMPLICIT_FB),
 	DEVICE_FLG(0x0499, 0x1764, /* Yamaha MODX M, 5 stereo, MIDI 2.0 */

---
base-commit: 5147b49e583a1bf9e37ced3b9f97d51a9b5c4282
change-id: 20261217-ur44-skip-iface-setup-308532f407f2

Best regards,
--  
Petr Mrázek <peterix@gmail.com>

