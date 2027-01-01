From: Vitaly Babiy <vbabiy86@gmail.com>
Subject: [PATCH v2 0/3] ALSA: usb-audio: fix clicks from bogus feedback on
 the Topping D90 III
Date: Fri, 01 Jan 2027 13:43:50 -0500
Message-Id: <20270101-d90-feedback-v2-0-72a424a36c8a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4XM2pq2WBBW/odh0ccAo0JNi0RD+
 u8Crl2e5NxzF4gYCCPU2QIBZ4rkxxXkIQPb67FDRm5lkFwWQsqKuYqzFtEZbe9MqNNZVdqhkgb
 WyTNgS+89d21+HF/mhnbaGpvRU5x8+Ox/s9i8P+lZMM5UmeeWF7oUprh0g6bH0foBmpTSFxu4K
 Ca6AAAA
X-Change-ID: 20261229-d90-feedback-154859ade52b
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Dimitri Wegner <d@zerovolt.org>, 
 linux-kernel@vger.kernel.org, Vitaly Babiy <vbabiy86@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798829032; l=3706;
 i=vbabiy86@gmail.com; s=d90; h=from:subject:message-id;
 bh=fSiSOc7BIrGyNyB+iej5JvzvRaB5EK5oUAGq3805acM=;
 b=yyo20qFHseGdNwvkg/7+z2A/NB69NI1hzprWOH4UdGMtpu6F2xNS1m8Kg5pCo5Yl37AvWfqHr
 Yds1poekkiyC9CriYYS8QXdziHQLMsrF5swBPbyrCqMb2Zm5s86YxvH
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

1. Keep the last accepted rate, not nominal.  Snapping to nominal still
   left the odd click during long bursts of EQ writes (dragging a
   band), because the DAC's real clock is not exactly nominal.

2. Check the feedback range before the quirk.  Otherwise a bogus first
   value can leave a wrong format shift in place for the whole stream,
   because the quirk catches every later value before the existing
   re-detect check can run.

Patches 1 and 2 also change behaviour for the Mayflower ARC AMP:
implausible values there now keep its last accepted rate rather than
nominal, and the range check runs first.
Dimitri, I have no way to test that device; does it look right to you?

Tested on 7.4 (CachyOS, clang build) with the D90 III on fw 0.57.
v1 at 48 kHz: a tone with 20 EQ writes went from 3-5 audible clicks
(up to 20/20 on some ports) to none, and continuous band drags are
clean.  v2 has been in use at 48 and 192 kHz: a usbmon capture of band
drags at 192 kHz had 3453 bogus feedback values (3179 within 25 ms of
a HID write), all ignored, and the OUT packets stayed at 24 frames
apart from normal +/-1 clock tracking.  At 192 kHz the DAC still makes
a faint static while a band is being dragged; the USB stream is steady
then, so I believe that comes from the DAC applying new filter
coefficients, not from the driver.
Patch 2 was checked against a model of snd_usb_handle_sync_urb() fed
the case from the v1 review and 4000 random bursts of bogus values;
the case it fixes (a bogus first value) has not been reproduced on the
device itself.  I can share the model and the usbmon captures (Linux, and Windows in a VM).

Tool use: I worked on this with an AI coding assistant (Claude Code,
Claude Opus 5.5).  It analysed the usbmon captures, traced the clicks to
snd_usb_handle_sync_urb(), and wrote the three patches and their
changelogs.  I ran the listening and capture tests (Linux, macOS, and
Windows in a VM), have reviewed the changes, and can answer questions
about them.

Signed-off-by: Vitaly Babiy <vbabiy86@gmail.com>
---
Changes in v2:
- Patch 1: return early on implausible feedback instead of writing
  ep->freqm back to itself (Sashiko review).
- Patch 2: replaced.  v1 reset freqshift only when the rejected value was
  the one the shift was just guessed from, which missed a bogus first
  value that lands inside the snap window once shifted (Sashiko review).
  v2 runs the existing out-of-range/re-detect check before the quirk.
- Patch 3: unchanged apart from the comment wording.
- Link to v1: https://patch.msgid.link/20261229-d90-feedback-v1-0-5733c06a71b6@gmail.com

---
Vitaly Babiy (3):
      ALSA: usb-audio: keep the last accepted rate on implausible feedback
      ALSA: usb-audio: check the feedback range before snap_fb_quirk
      ALSA: usb-audio: add snap_fb_quirk for the Topping D90 III Discrete

 sound/usb/endpoint.c | 34 ++++++++++++++++++----------------
 sound/usb/quirks.c   | 11 ++++++++---
 2 files changed, 26 insertions(+), 19 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261229-d90-feedback-154859ade52b

Best regards,
--  
Vitaly Babiy <vbabiy86@gmail.com>

