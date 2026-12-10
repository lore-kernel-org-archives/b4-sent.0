From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH RFC v2 0/4] ALSA: usb-audio: allow user-defined mixer
 volume ranges
Date: Thu, 10 Dec 2026 12:54:21 +0800
Message-Id: <20261210-sound-rfc-v2-0-945612822bbf@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ6CMBBFr0JmbU0ZqEFXJiYewK1hAe0gY0xrW
 tpgCHcXcOvy/by8P0EgzxTglE3gKXFgZxfAXQa6b+yDBJuFASUecpRHEVy0RvhOC4VYdVoWrSo
 lLP7bU8fj1rrD7XqB+jeG2D5JD2tl1XoOg/Of7THlm/wnnnIhhWkqpKpE0xTq/GIbx72hBPU8z
 1/SkRp4uQAAAA==
X-Change-ID: 20261209-sound-rfc-5228fc03b540
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Chris Chiu <chris.chiu@canonical.com>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796878472; l=4378;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=3F4QRBFOMpZmRN+K9X76fSZTAj9YwmA+++zLREMMEAQ=;
 b=Rkaw/Kn0BjmSeuf4eG/LnGEv2wrB+JS5l5l03Stj8o/D3kVg3IE3Sp5ibYlUu2W+UeyiwQEAw
 uHkrp+CHOQEDgAXVXbljT5VzGJDfFFkdqvNKrQaKMW9c3pDyEBS9Hi+
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

As discussed during the submission of the ECHO-A quirk [1], some USB
audio devices mute the output over part of their reported volume range.
A module parameter would allow affected users to test corrected ranges
without rebuilding the kernel or disabling hardware volume control
altogether.

This series proposes a read-only mixer_range string parameter accepting
a comma-separated list of entries in the following format:

    VID:PID:IFACE:UNIT:min=VALUE

For example:

    snd_usb_audio.mixer_range=3302:12c5:0:16:min=-14464

Matching by USB ID, AudioControl interface and Feature Unit ID avoids
depending on the device probe order or the generated ALSA control names.
The parameter is parsed when creating the mixer; malformed entries are
ignored with a warning. The first patch exposes the mixer resolution in
the usbmixer proc file to help users determine the correct values.

The static table replaces the fixed range corrections matched by USB
ID and control name. It uses glob_match() to retain both exact and
substring matching and supports setting the minimum, maximum and
resolution independently. The conditional UDA1321/N101 quirk remains
in volume_control_quirks(). The ESS Technology Asus USB DAC (0495:3042)
now uses a fixed minimum of -90 based on the -23040 reported in
commit 4020d1ccbe55; confirmation for other firmware would be welcome.

As an example of a rule obtained from a user report, the ECHO-A quirk
can match the exact interface and Feature Unit ID, with the legacy
name match retained as a fallback. Special quirks are applied first,
followed by the static table and then a valid user rule. User overrides
are limited to ordinary Feature Unit volumes with standard dB reporting
and a range available at probe; device-specific dB/TLV and minimum-mute
quirks are left unchanged.

Only the minimum user override is implemented for now. The key=value
syntax and the static range rule fields allow extending the option to
max and res without changing how the device and control are selected.

Feedback on whether this parameter format is sufficiently generic and
readable would be appreciated.

Codex (GPT-6.2) was used to draft the implementation and documentation,
prepare commit messages and the offline test harness, and revise the
implementation based on Sashiko's review and maintainer feedback.

[1] https://lore.kernel.org/all/20261208-sound-v1-1-07249d6ccc40@linux.dev/

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
Changes in v2:
- Hold the mixer mutex while dumping controls in procfs.
- Use a string module parameter and parse it when creating the mixer.
- Require four-digit VID and PID fields with optional 0x prefixes.
- Restrict the override to Feature Unit controls explicitly.
- Convert fixed range corrections into a static table using glob name
  patterns, leaving the conditional quirk in volume_control_quirks().
- Add ID-based range matching and show it with the ECHO-A quirk.
- Apply special quirks before the static table and user rules; limit
  user overrides to standard dB controls with ranges available at probe.
- Describe tool usage in the cover letter instead of using Assisted-by
  trailers.
- Link to v1: https://patch.msgid.link/20261209-sound-rfc-v1-0-da82e842da35@linux.dev

To: Jaroslav Kysela <perex@perex.cz>
To: Takashi Iwai <tiwai@suse.com>
To: Jonathan Corbet <corbet@lwn.net>
To: Shuah Khan <skhan@linuxfoundation.org>
To: Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-doc@vger.kernel.org

---
Cryolitia PukNgae (4):
      ALSA: usb-audio: report mixer resolution in procfs
      ALSA: usb-audio: move fixed mixer range quirks into a table
      ALSA: usb-audio: allow overriding mixer volume minima
      ALSA: docs: document the mixer_range USB audio parameter

 Documentation/sound/alsa-configuration.rst |  32 ++
 sound/usb/Kconfig                          |   1 +
 sound/usb/mixer.c                          | 599 ++++++++++++++++++++++-------
 sound/usb/mixer.h                          |   6 +
 4 files changed, 498 insertions(+), 140 deletions(-)
---
base-commit: e5f6eae012fbc6139c1919eaa0451c12347597ee
change-id: 20261209-sound-rfc-5228fc03b540

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

