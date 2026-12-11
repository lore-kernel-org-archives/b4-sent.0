From: Andrei Aleksandrov <aladex@gmail.com>
Subject: [PATCH v5 0/2] ALSA: usb-audio: Make the EPOS GSX 1000 v2 volume
 ring work
Date: Fri, 11 Dec 2026 22:12:56 +0100
Message-Id: <20261211-gsx1000-v5-0-761e5f981bfc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOQQ6CMBAF0KuYrq2Zmba0deU9jIsCBWtUDFWCI
 dzdgguixuVP/vszA4u+DT6y7Wpgre9CDM01BbVeseLorrXnoUyZEVCGSJrXsUcA4FZBRVZrCQZ
 Yat9aX4V+Xtof3jk+8pMv7hOfGscQ7037nE91OPV+VzvkwI0QSslC6NzQrr64cN4UzYVNqx39c
 ZQcuPQSVOiodN9OLI4QFyeSsz6XVltd5sp8O/nHyeSEy7LMYamk+bg3juMLnIKzkFgBAAA=
X-Change-ID: 20261127-gsx1000-950f29774080
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 linux-input@vger.kernel.org, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Andrei Aleksandrov <aladex@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797023576; l=4389;
 i=aladex@gmail.com; s=20261127; h=from:subject:message-id;
 bh=n5rTWJFULpTb1ncfISgI1sf5oAj/hSxCQWEDVxH8ZMw=;
 b=B2lBtyPvGMnzvWFRnmxxzixz9yfT2I7TliyuCX0mH7c6PSz7DMwgT+6NE1ih3qkSTm8HmAz1A
 3ZPl37o2LaQDULHNsvFi1yPKohl1DnQhl0++idpfNA7IoruLSnQN2SH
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

Patch 1 replaces the 1 dB FU 12 volume with a 0..100 control that writes
the exact values measured from Windows, with a DB_RANGE TLV fitted to
them. Patch 2 answers the ring's Vol+/Vol- in the driver with the Windows
step: an input handler with a .filter callback swallows
KEY_VOLUMEUP/KEY_VOLUMEDOWN from this card's own HID interface only.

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
Andrei Aleksandrov (2):
      ALSA: usb-audio: Add Windows volume scale quirk for EPOS GSX 1000 v2
      ALSA: usb-audio: Handle the EPOS GSX 1000 v2 volume ring in the driver

 sound/usb/mixer_maps.c   |  11 ++
 sound/usb/mixer_quirks.c | 416 +++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 427 insertions(+)
---
base-commit: 486060b97284c95384744f030706f89e1980a46e
change-id: 20261127-gsx1000-950f29774080

Best regards,
--  
Andrei Aleksandrov <aladex@gmail.com>

