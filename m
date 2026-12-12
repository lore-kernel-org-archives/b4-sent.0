From: Andrei Aleksandrov <aladex@gmail.com>
Subject: [PATCH v6 0/3] ALSA: usb-audio: Make the EPOS GSX 1000 v2 volume
 ring work
Date: Sat, 12 Dec 2026 11:12:09 +0100
Message-Id: <20261212-gsx1000-v6-0-70a833d73e24@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOTW7CMBAF4Ksgr2s0M/7vinugLmzHDq4KqWIaU
 aHcvQ4sqEBZPul9b+bKahpLqux9c2Vjmkotw6kF/bZh8eBPfeKla5kRkEYkw/t6QQDgTkEmZ4w
 EC6y1v8eUy+W2tP+45/oTPlM8L3xpHEo9D+Pv7dSES+91dUIO3AqhlIzCBEu7/ujL1zYOR7asT
 rTiqDnw7SXI6Knzz048HCE+nGjOpSCdcaYLyj47ueJkc8JrrT12StqXe2rFqeaMxqSysxhy/O/
 mef4D9XjFuJABAAA=
X-Change-ID: 20261127-gsx1000-950f29774080
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 linux-input@vger.kernel.org, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Andrei Aleksandrov <aladex@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797070329; l=4844;
 i=aladex@gmail.com; s=20261127; h=from:subject:message-id;
 bh=kLKe29+JJfsrJIkw3sbl9PTtqE9zvRxIsNbYeFleWPg=;
 b=x2rKrli7GtFaP1rRIhZrnEcYwbV9zUb4tXJvV0W0BPG6J0FpP6qBhydX15O/pcclKT7UtBcBL
 d1MARLWgYoQBtNTDLydNyWuHhZkjXGqWBWJw14kLgTI03D9rpbkGnpw
X-Developer-Key: i=aladex@gmail.com; a=ed25519;
 pk=BRFQEVGQ1X027TItMW+SIsAtbYscopzlk1EJT8Girkg=
X-Endpoint-Received: by B4 Relay for aladex@gmail.com/20261127 with auth_id=1663
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The volume ring of the EPOS / Sennheiser GSX 1000 v2 has never worked on
Linux: turning it makes the volume oscillate or run down, and the usual
workaround is to disable it with a hwdb rule [1][2][3]. This series makes
it behave as on Windows, based on USB captures of the Windows inbox
driver (usbaudio.sys + HID, there is no vendor driver):

- the ring sends HID Vol+/Vol- until the volume the host writes to FU 12
  matches the ring position, and compares it with 1/256 dB precision;
- Windows writes fractional dB values from its 0..100 % scale to
  channels 1 and 2 of FU 12, in 2 % steps per ring detent.

Patch 1 renames the DualSense input handle connect/disconnect helpers
so the GSX quirk can share them. Patch 2 replaces the 1 dB FU 12 volume
with a 0..100 control that writes the exact values measured from
Windows, with a DB_RANGE TLV fitted to them. Patch 3 answers the ring's
Vol+/Vol- in the driver with the Windows step: an input handler with a
.filter callback swallows KEY_VOLUMEUP/KEY_VOLUMEDOWN from this card's
own HID interface only.

With the TLV, PipeWire and PulseAudio map their volume through the dB
curve, so the desktop percent differs from the number on the device
display (50 on the device shows as 67 %). I'll propose a udev rule to
PipeWire that sets ACP_IGNORE_DB for this device; with that rule the two
match, tested here.

Only 1395:00b1 is enabled. The GSX 1000 v1 (005e, 00a0) and GSX 1200
(005f, 00a1) are likely similar, but I have no captures of them.

The captures, their decoding and a DKMS package of the same code (in
use on 7.3) are at https://github.com/Aladex/epos-gsx.

Disclosure: the reverse engineering and these patches were prepared with
the help of an AI coding assistant. I reviewed the code, and I tested it
on my own device; the captures are from my hardware.

[1] https://bugs.launchpad.net/bugs/1821496
[2] https://gitlab.freedesktop.org/pipewire/pipewire/-/issues/3714
[3] https://github.com/evilphish/sennheiser-gsx-1000

Signed-off-by: Andrei Aleksandrov <aladex@gmail.com>
---
Changes in v6:
- New patch 1: share the input handle connect/disconnect helpers with
  the DualSense quirk instead of copying them (suggested by the Sashiko
  AI review).
- Link to v5: https://patch.msgid.link/20261211-gsx1000-v5-0-761e5f981bfc@gmail.com

Changes in v5:
- Patch 2: run the ring work on the freezable workqueue, so it does not
  race with system suspend and resume.
- Patch 2: take a runtime PM reference on the control interface in the
  ring work instead of snd_usb_lock: probe and resume raise chip->active
  without runtime PM references, and the work is not synchronized with
  them, so snd_usb_autosuspend() could drop references it never took.
- Patch 2: unregister the input handler and cancel the work on
  disconnect, not when the card is finally freed.
- All three reported by the Sashiko AI review. Its suggestion to share
  the input handle connect/disconnect helpers with the DualSense quirk
  is left out to keep the DualSense code untouched; I can do it as a
  follow-up if you prefer.
- Link to v4: https://patch.msgid.link/20261211-gsx1000-v4-0-3a666a1d548a@gmail.com

Changes in v4:
- Update the cached volume only after both USB writes succeed, and write
  again after a failed write even if the value is unchanged: a partial
  write could leave the channels apart, and a reader could see a value
  that never reached the device. Reported by the Sashiko AI review.
- Link to v3: https://patch.msgid.link/20261211-gsx1000-v3-0-9eb49797db58@gmail.com

Changes in v3:
- Add a DB_RANGE TLV to the volume control (requested by Takashi Iwai).
- Drop the RFC prefix and the design questions from the cover letter.
- Link to v2: https://patch.msgid.link/20261127-gsx1000-v2-0-0a0f20f1a2da@gmail.com

Changes in v2:
- Take the snd_usb_lock reference before vol->lock everywhere: taking it
  under vol->lock could autoresume the device, and the resume callback
  takes vol->lock (self-deadlock). Reported by the Sashiko AI review.
  Tested by forcing the device into runtime suspend and setting the
  volume from it.
- Link to v1: https://patch.msgid.link/20261127-gsx1000-v1-0-833554c37b82@gmail.com

---
Andrei Aleksandrov (3):
      ALSA: usb-audio: Make the DualSense input handle helpers generic
      ALSA: usb-audio: Add Windows volume scale quirk for EPOS GSX 1000 v2
      ALSA: usb-audio: Handle the EPOS GSX 1000 v2 volume ring in the driver

 sound/usb/mixer_maps.c   |  11 ++
 sound/usb/mixer_quirks.c | 390 ++++++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 395 insertions(+), 6 deletions(-)
---
base-commit: 486060b97284c95384744f030706f89e1980a46e
change-id: 20261127-gsx1000-950f29774080

Best regards,
--  
Andrei Aleksandrov <aladex@gmail.com>

