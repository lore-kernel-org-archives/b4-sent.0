From: Vitaly Babiy <vbabiy86@gmail.com>
Date: Fri, 01 Jan 2027 13:43:52 -0500
Subject: [PATCH v2 2/3] ALSA: usb-audio: check the feedback range before
 snap_fb_quirk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-d90-feedback-v2-2-72a424a36c8a@gmail.com>
References: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
In-Reply-To: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798829032; l=2536;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=71RqALNbK/tAwehrRPmGOEcpfeRylMg31Xbr/63UJtM=;
 b=aEICltATrgqOLkA+Zl6OhCeW8rKHt6D2W30jlTTJu46+LIhBq4xWLxmQVn9brEEcKJFVZrS//
 FhCDX0HR04yAhw9FQyQxFeiZ3tgv+r72ooFiIvos4hmEEVm9CNDY8kV
X-Developer-Key: i=vbabiy86@gmail.com; a=ed25519;
 pk=C5vwS2dqUOSYoYcu+sm5CIMKNJCGxzm+SJ9z8Y/Ecno=
X-Endpoint-Received: by B4 Relay for vbabiy86@gmail.com/d90 with auth_id=2050
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The feedback format (ep->freqshift) is guessed from the first feedback
value of a stream.  If that value is bogus, the guessed shift is wrong,
and the "out of range, re-detect" check is what normally corrects it on
the next value.

With snap_fb_quirk that check is never reached for a wrong shift: valid
values shifted the wrong way are far from nominal, so the quirk catches
them first and replaces them with an in-range rate.  If the bogus first
value itself lands within 1/128 of nominal once shifted (for example
0x0.c100 << 3 = 0x6.0800 at 48 kHz), it is accepted, and the stream then
runs at that rate until it is restarted.

Do the range check first.  A power-of-two error in the shift always puts
a valid value outside [7/8, 3/2] of nominal, so the next valid value now
resets freqshift and the one after it is decoded correctly; the quirk
then only sees values in the right format.

Fixes: 0572664718e2 ("ALSA: usb-audio: Add feedback snap quirk for Mayflower ARC AMP")
Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
 sound/usb/endpoint.c | 29 +++++++++++++++--------------
 1 file changed, 15 insertions(+), 14 deletions(-)

diff --git a/sound/usb/endpoint.c b/sound/usb/endpoint.c
index db052dcf5..5c57b0a75 100644
--- a/sound/usb/endpoint.c
+++ b/sound/usb/endpoint.c
@@ -1911,6 +1911,15 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 	else
 		f >>= -ep->freqshift;
 
+	if (unlikely(f < ep->freqn - ep->freqn / 8 || f > ep->freqmax)) {
+		/*
+		 * Out of range; maybe the shift value is wrong.
+		 * Reset it so that we autodetect again the next time.
+		 */
+		ep->freqshift = INT_MIN;
+		return;
+	}
+
 	if (unlikely(sender->snap_fb_quirk) &&
 	    (f < ep->freqn - ep->freqn / 128 ||
 	     f > ep->freqn + ep->freqn / 128)) {
@@ -1928,19 +1937,11 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 		return;
 	}
 
-	if (likely(f >= ep->freqn - ep->freqn / 8 && f <= ep->freqmax)) {
-		/*
-		 * If the frequency looks valid, set it.
-		 * This value is referred to in prepare_playback_urb().
-		 */
-		guard(spinlock_irqsave)(&ep->lock);
-		ep->freqm = f;
-	} else {
-		/*
-		 * Out of range; maybe the shift value is wrong.
-		 * Reset it so that we autodetect again the next time.
-		 */
-		ep->freqshift = INT_MIN;
-	}
+	/*
+	 * The frequency looks valid: set it.
+	 * This value is referred to in prepare_playback_urb().
+	 */
+	guard(spinlock_irqsave)(&ep->lock);
+	ep->freqm = f;
 }
 

-- 
2.98.0

