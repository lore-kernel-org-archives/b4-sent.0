From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH RFC 0/3] ALSA: usb-audio: allow user-defined mixer volume
 ranges
Date: Wed, 09 Dec 2026 12:34:44 +0800
Message-Id: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3eL80rwU3aK0ZF1TIyOLtGQD4yRTEwMloPqCotS0zAqwWdFKQW7
 OSrEQweLSpKzU5BKQKUq1tQAtI8B9cgAAAA==
X-Change-ID: 20261209-sound-rfc-5228fc03b540
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796790887; l=2231;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=LHzlkVQAfueMac2cNwpWkkM8eGbZ/nd8EUye/EqfQbI=;
 b=K4fdCozjyLIYDtdOrz5SkF+AEOUtjs7g3Sj8ZWahI2A/cbGnyt7JQ/cLgbDxC4STMBWiATH2D
 diGKyvJaoyuDHDLaITB2LBprUBvOvXRxOMoHx/lL78qSPf2ZxGCmCnF
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

As discussed during the submission of the ECHO-A quirk [1], some USB
audio devices mute the output over part of their reported volume range.
A module parameter would allow affected users to test corrected ranges
without rebuilding the kernel or disabling hardware volume control
altogether.

This series proposes a mixer_range module parameter accepting a
comma-separated list of entries in the following format:

    VID:PID:IFACE:UNIT:min=VALUE

For example:

    snd_usb_audio.mixer_range=3302:12c5:0:16:min=-14464

Matching by USB ID, AudioControl interface and Feature Unit ID avoids
depending on the device probe order or the generated ALSA control names.
The first patch also exposes the mixer resolution in the usbmixer proc
file to help users determine the correct values.

Only the minimum value override is implemented for now, but the format
could also accommodate other range parameters, such as max and res,
if needed in the future.

Feedback on whether this parameter format is sufficiently generic and
readable would be appreciated.

The module parameter was tested on a TTGK Technology ECHO-A
(3302:12c5) running Linux 7.4-rc6. All ten test cases passed, covering
valid and invalid range overrides, non-matching entries, multiple
entries and malformed parameters. PCM playback was also verified.

Codex was used to assist with the implementation, documentation,
commit messages and offline tests.

[1] https://lore.kernel.org/all/20261208-sound-v1-1-07249d6ccc40@linux.dev/

Cc: zhanjun@uniontech.com
Cc: kernel@uniontech.com

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
Cryolitia PukNgae (3):
      ALSA: usb-audio: report mixer resolution in procfs
      ALSA: usb-audio: allow overriding mixer volume minima
      ALSA: docs: document the mixer_range USB audio parameter

 Documentation/sound/alsa-configuration.rst |  29 +++++++
 sound/usb/mixer.c                          | 120 ++++++++++++++++++++++++++++-
 2 files changed, 146 insertions(+), 3 deletions(-)
---
base-commit: e5f6eae012fbc6139c1919eaa0451c12347597ee
change-id: 20261209-sound-rfc-5228fc03b540

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

