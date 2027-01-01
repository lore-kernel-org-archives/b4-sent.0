From: Vitaly Babiy <vbabiy86@gmail.com>
Date: Fri, 01 Jan 2027 13:43:51 -0500
Subject: [PATCH v2 1/3] ALSA: usb-audio: keep the last accepted rate on
 implausible feedback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-d90-feedback-v2-1-72a424a36c8a@gmail.com>
References: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
In-Reply-To: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798829032; l=2392;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=MRKjgNoWxBIc/aUlWp9BciqQizSbMDKXfkbQ25Q9UWA=;
 b=KTmHaCMqXwy/p25Lhvrqi1WxNr9GEiduq1IDoAMpOaD0WJ+sNv5NQtf2Sy/PWNu8GfMBgMawd
 xJcf8r0TJgsCaByS7G3ADgH/tBr3WSAnwsjTea0XkwU0rmZ6P75xyMl
X-Developer-Key: i=vbabiy86@gmail.com; a=ed25519;
 pk=C5vwS2dqUOSYoYcu+sm5CIMKNJCGxzm+SJ9z8Y/Ecno=
X-Endpoint-Received: by B4 Relay for vbabiy86@gmail.com/d90 with auth_id=2050
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snap_fb_quirk replaces implausible feedback with the nominal rate.  A
device whose real clock differs slightly from nominal then plays at the
wrong rate for as long as the bogus values last, and with frequent or
long bursts of them the device's buffer drifts until it glitches.

Return early instead, like the f == 0 case does: ep->freqm keeps the
last accepted value.  It is initialised to the nominal rate when the
endpoint is set up, so a device that sends bogus feedback before any
valid value still gets nominal.

Fixes: 0572664718e2 ("ALSA: usb-audio: Add feedback snap quirk for Mayflower ARC AMP")
Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
 sound/usb/endpoint.c | 5 +++--
 sound/usb/quirks.c   | 4 ++--
 2 files changed, 5 insertions(+), 4 deletions(-)

diff --git a/sound/usb/endpoint.c b/sound/usb/endpoint.c
index 02f0049ca..db052dcf5 100644
--- a/sound/usb/endpoint.c
+++ b/sound/usb/endpoint.c
@@ -1918,13 +1918,14 @@ static void snd_usb_handle_sync_urb(struct snd_usb_endpoint *ep,
 		 * Feedback deviates from nominal far beyond what real
 		 * clock differences can explain.  This firmware can get
 		 * stuck at nominal+1 sample per frame, causing audible
-		 * pops.  Trust the nominal rate instead.
+		 * pops.  Ignore the value and keep the last accepted rate
+		 * (nominal until one is accepted).
 		 */
 		dev_warn_ratelimited(&ep->chip->dev->dev,
 				     "EP 0x%x: ignoring implausible feedback 0x%x.%04x (nominal 0x%x.%04x)\n",
 				     ep->ep_num, f >> 16, f & 0xffff,
 				     ep->freqn >> 16, ep->freqn & 0xffff);
-		f = ep->freqn;
+		return;
 	}
 
 	if (likely(f >= ep->freqn - ep->freqn / 8 && f <= ep->freqmax)) {
diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index 0b325ea56..580db7c9f 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2209,8 +2209,8 @@ void snd_usb_endpoint_start_quirk(struct snd_usb_endpoint *ep)
 	/*
 	 * Mayflower ARC AMP DAC (MAG Technology USB front-end): the
 	 * feedback can get stuck at nominal+1 sample per frame, causing
-	 * pops every 1-2 sec until stream restart.  Snap implausible
-	 * feedback to nominal.
+	 * pops every 1-2 sec until stream restart.  Ignore implausible
+	 * feedback and keep the last accepted rate.
 	 */
 	if (ep->chip->usb_id == USB_ID(0x0493, 0x4170) &&
 	    ep->type == SND_USB_ENDPOINT_TYPE_SYNC)

-- 
2.98.0

