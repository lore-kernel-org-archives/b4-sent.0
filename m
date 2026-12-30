From: Vitaly Babiy <vbabiy86@gmail.com>
Subject: [PATCH 0/3] ALSA: usb-audio: fix clicks from bogus feedback on the
 Topping D90 III
Date: Tue, 29 Dec 2026 19:48:19 -0500
Message-Id: <20261229-d90-feedback-v1-0-5733c06a71b6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNL3RRLA9201NSUpMTkbF1DUxMLU8vElFRToyQloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loAWU8FF3AAAAA=
X-Change-ID: 20261229-d90-feedback-154859ade52b
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798591699; l=2532;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=9WsMwWdG/gyS8/t7Z1S9eMayGIwKH/Cf4FVzLUUtJ78=;
 b=oHgHrgXCu/d6jeb4BSaX6g4pfyPiYZsZe1Zn9y8PX8e+bJp7N53mGAJa6SrEAnJLNMJHiIbT/
 /T/DpssRGu2DIxtZ16sJIkZR/wtdwbANvsyN3vipash7ccrOdZtJZof
X-Developer-Key: i=vbabiy86@gmail.com; a=ed25519;
 pk=C5vwS2dqUOSYoYcu+sm5CIMKNJCGxzm+SJ9z8Y/Ecno=
X-Endpoint-Received: by B4 Relay for vbabiy86@gmail.com/d90 with auth_id=2050
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Topping D90 III Discrete returns bogus explicit-feedback values for
about 12 ms after every HID output report (its PEQ control).  Linux
follows them and plays up to ~9% fast for a moment, so every EQ change
clicks; Windows and macOS ignore them.

v7.4 already has snap_fb_quirk (from the Mayflower ARC AMP), which
catches these values.  Patch 3 enables it for the D90 III.  Patches 1
and 2 make the quirk itself more robust; both came out of testing it
with this DAC:

1. Snap to the last accepted rate, not nominal.  Snapping to nominal
   still left the odd click during long bursts of EQ writes (dragging a
   band), because the DAC's real clock is not exactly nominal.

2. If a stream's very first feedback value is bogus, the format shift
   is guessed from it and then never corrected, because the quirk
   snaps every later value before the existing re-detect path can run.
   Guess again from the next value instead.

Patch 1 also changes behaviour for the Mayflower ARC AMP: implausible
values there now snap to its last accepted rate rather than nominal.
Dimitri, I have no way to test that device; does it look right to you?

Tested on 7.4 (CachyOS, clang build) with the D90 III on fw 0.57 at
48 kHz: a tone with 20 EQ writes went from 3-5 audible clicks (up to
20/20 on some ports) to none, and continuous band drags are clean.
Patch 2 is build-tested and running here, but the case it fixes (a
bogus first value) has not been reproduced on purpose.  I can share the
usbmon captures (Linux, and Windows in a VM).

Tool use: I worked on this with an AI coding assistant (Claude Code,
Claude Opus 5.5).  It analysed the usbmon captures, traced the clicks to
snd_usb_handle_sync_urb(), and wrote the three patches and their
changelogs.  I ran the listening and capture tests (Linux, macOS, and
Windows in a VM), have reviewed the changes, and can answer questions
about them.

Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
Vitaly Babiy (3):
      ALSA: usb-audio: snap implausible feedback to the last accepted rate
      ALSA: usb-audio: re-detect feedback format after an implausible first value
      ALSA: usb-audio: add snap_fb_quirk for the Topping D90 III Discrete

 sound/usb/endpoint.c | 10 ++++++++--
 sound/usb/quirks.c   |  9 +++++++--
 2 files changed, 15 insertions(+), 4 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261229-d90-feedback-154859ade52b

Best regards,
--  
Vitaly Babiy <vbabiy86@gmail.com>

