From: Vitaly Babiy <vbabiy86@gmail.com>
Date: Tue, 29 Dec 2026 19:48:21 -0500
Subject: [PATCH 2/3] ALSA: usb-audio: re-detect feedback format after an
 implausible first value
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-d90-feedback-v1-2-5733c06a71b6@gmail.com>
References: <20261229-d90-feedback-v1-0-5733c06a71b6@gmail.com>
In-Reply-To: <20261229-d90-feedback-v1-0-5733c06a71b6@gmail.com>
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798591699; l=1741;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=Zb33w9CZUEWcuDpISZnNAHHDeovdgqi7fzxP5JF7mjg=;
 b=ajhPIMg/6sJWcj9APMYgTWA+I2rT8r5LXhf68UDwFujYnkw8T+JM/oxpYEEQY8ttqDSsq3jFF
 PKfsJy15xjFAiLla2UXRlpEd/PaW4Vq9ND2YQUvbNfQcs9nGLQ5O1m7
X-Developer-Key: i=vbabiy86@gmail.com; a=ed25519;
 pk=C5vwS2dqUOSYoYcu+sm5CIMKNJCGxzm+SJ9z8Y/Ecno=
X-Endpoint-Received: by B4 Relay for vbabiy86@gmail.com/d90 with auth_id=2050
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The feedback format (ep->freqshift) is guessed from the first feedback
value of a stream.  If that value is bogus, the guess is wrong.  On a
snap_fb_quirk device the wrong shift then sticks: every later, valid
value looks implausible once shifted and is snapped too, so the
"out of range, re-detect" path below is never reached and the stream
runs at the snapped rate until it is restarted.

When a quirked device's implausible value is the one the format was
just guessed from, reset freqshift so the next value is used instead.

Fixes: 0572664718e2 ("ALSA: usb-audio: Add feedback snap quirk for Mayflower ARC AMP")
Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
 sound/usb/endpoint.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/sound/usb/endpoint.c b/sound/usb/endpoint.c
index 1f6b2cddd..5c444fd30 100644
--- a/sound/usb/endpoint.c
+++ b/sound/usb/endpoint.c
@@ -1770,6 +1770,7 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 				    const struct urb *urb)
 {
 	int shift;
+	bool detected = false;
 	unsigned int f;
 	unsigned long flags;
 
@@ -1906,6 +1907,7 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 			shift--;
 		}
 		ep->freqshift = shift;
+		detected = true;
 	} else if (ep->freqshift >= 0)
 		f <<= ep->freqshift;
 	else
@@ -1926,6 +1928,9 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 				     ep->ep_num, f >> 16, f & 0xffff,
 				     ep->freqn >> 16, ep->freqn & 0xffff);
 		f = ep->freqm;
+		/* the format was guessed from a bogus value: guess again */
+		if (detected)
+			ep->freqshift = INT_MIN;
 	}
 
 	if (likely(f >= ep->freqn - ep->freqn / 8 && f <= ep->freqmax)) {

-- 
2.98.0

