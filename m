From: Vitaly Babiy <vbabiy86@gmail.com>
Date: Fri, 01 Jan 2027 13:43:53 -0500
Subject: [PATCH v2 3/3] ALSA: usb-audio: add snap_fb_quirk for the Topping
 D90 III Discrete
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-d90-feedback-v2-3-72a424a36c8a@gmail.com>
References: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
In-Reply-To: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798829032; l=2101;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=OTJD5WbygAcA09PoIuLaB0Se1+8iySzr3gIncc+tN94=;
 b=2QyrNqBox56ZElVCWC7W+xt6FeZSZzeYjgt9q9di8x3eSOy3c6DrMCEJ6OlKro8Tl9IjuqRxn
 ON8twahee5fBkbjkeSr6BiR/eRZUjrXzKrB1SJqe6cGv+8qfJEZKAmU
X-Developer-Key: i=vbabiy86@gmail.com; a=ed25519;
 pk=C5vwS2dqUOSYoYcu+sm5CIMKNJCGxzm+SJ9z8Y/Ecno=
X-Endpoint-Received: by B4 Relay for vbabiy86@gmail.com/d90 with auth_id=2050
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Topping D90 III Discrete (152a:8750, firmware 0.57) has a parametric
EQ controlled with HID output reports on interface 3.  For about 12 ms
after every report, even one the DAC ignores, its explicit feedback
endpoint (0x81) returns values with a zero integer part: 0x0.d15b,
0x0.5040, 0x0.247f ... instead of 0x6.0000 (6 samples per microframe at
48 kHz).

snd_usb_handle_sync_urb() treats such a value as a format change and
re-detects the shift from the next bogus value, which lands a few
percent above nominal.  Playback then runs up to ~9% fast (56-byte
instead of 48-byte packets at 48 kHz/32-bit stereo) until a valid value
returns: one audible click per HID report, so dragging an EQ band
crackles.  A usbmon capture shows the bogus values on Linux, and a
capture of the same device driven by Windows shows them too: Windows
keeps its packet sizes steady, and macOS plays without clicks.

Enable snap_fb_quirk for the device.  With it and the two previous
patches, a 48 kHz test tone with 20 EQ writes and continuous band drags
play without clicks.

Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
 sound/usb/quirks.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index 580db7c9f..b7f02940d 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2211,8 +2211,13 @@ void snd_usb_endpoint_start_quirk(struct snd_usb_endpoint *ep)
 	 * feedback can get stuck at nominal+1 sample per frame, causing
 	 * pops every 1-2 sec until stream restart.  Ignore implausible
 	 * feedback and keep the last accepted rate.
+	 *
+	 * Topping D90 III Discrete: for ~12 ms after each HID output
+	 * report (its PEQ control), the feedback endpoint returns values
+	 * with a zero integer part, e.g. 0x0.d15b instead of 0x6.0000.
 	 */
-	if (ep->chip->usb_id == USB_ID(0x0493, 0x4170) &&
+	if ((ep->chip->usb_id == USB_ID(0x0493, 0x4170) ||
+	     ep->chip->usb_id == USB_ID(0x152a, 0x8750)) &&
 	    ep->type == SND_USB_ENDPOINT_TYPE_SYNC)
 		ep->snap_fb_quirk = 1;
 }

-- 
2.98.0

