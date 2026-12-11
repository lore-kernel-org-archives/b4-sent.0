From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH RFC v3 0/4] ALSA: usb-audio: allow user-defined mixer
 volume ranges
Date: Fri, 11 Dec 2026 11:52:41 +0800
Message-Id: <20261211-sound-rfc-v3-0-1b82f044f69d@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ7CIBREr9KwFkN/i6GuTEw8gFvjosDHYgw10
 JKapneX4qYLlzOZ92YmAb3FQI7FTDxGG2zvUqh2BVFd6x5IrU6ZAINDCayhoR+dpt4oygGEUay
 SvGYk7d8ejZ2y60aulzO5/8owyieqYbWss86Gofef/BjLPP4jjyVlVLcCUNSg24qfXtaN015jz
 N4IG7JkWxIS2dQ89QJASrMll2X5Aka0/zPzAAAA
X-Change-ID: 20261209-sound-rfc-5228fc03b540
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Chris Chiu <chris.chiu@canonical.com>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796961162; l=4103;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=9il/JwcTXjWW/OK7Q3pwT4ATouqOpbkomodL6StahtE=;
 b=KLyUtT/II9vnYpzVbMOAY5TuCWnQ9YhM0SJpRK9Mw/TayRMOGlNDMrJGdOngO6l5GHtbQEoId
 egowQtDMK76AELAkm+Q7XJp7CxFRsIYV39Z4Vv3meYibCWansJPqhFI
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some USB audio devices mute the output over part of their reported
volume range, as discussed for the ECHO-A quirk [1]. This series lets
users determine a usable minimum without rebuilding the driver and
provides a table for incorporating the resulting quirks.

Following the v2 feedback, the device-specific range table and the
remaining special range quirks are kept in quirk/mixers/range.c. The
generic matching and range application stay in mixer.c. The table
can set min, max and res, and retains existing name-based matches
using glob patterns. The ECHO-A entry demonstrates an interface/unit
match for a quirk reported through the module parameter.

The read-only mixer_range module parameter accepts a comma-separated
list of VID:PID:IFACE:UNIT:min=VALUE entries. For example:

    snd_usb_audio.mixer_range=3302:12c5:0:16:min=-14464

The rules are applied after the special quirks and static table.
Only minimum overrides for ordinary Feature Unit volume controls
with standard dB reporting and a range available at probe are
supported. Device-specific dB/TLV and minimum-mute quirks remain
untouched. The usbmixer proc file also reports the resolution.

The ESS Technology Asus USB DAC (0495:3042) still uses a fixed minimum
of -90, based on the original report in commit 4020d1ccbe55.

The series builds with the Arch Linux kernel configuration. The v2
parameter was tested on an ECHO-A; the v3 offline regression tests
also cover the dB bounds reported by Sashiko.

Codex (GPT-6.2) assisted with the implementation, documentation,
commit messages, test harness and revisions based on review feedback.

[1] https://lore.kernel.org/all/20261208-sound-v1-1-07249d6ccc40@linux.dev/

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
Changes in v3:
- Move the static range table and special range quirks to
  quirk/mixers/range.c.
- Declare the cleanup variable at allocation.
- Recompute both dB bounds after a user override.
- Link to v2: https://patch.msgid.link/20261210-sound-rfc-v2-0-945612822bbf@linux.dev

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
 sound/usb/Makefile                         |   1 +
 sound/usb/mixer.c                          | 487 +++++++++++++++++++----------
 sound/usb/mixer.h                          |  24 ++
 sound/usb/mixer_quirks.h                   |   6 +
 sound/usb/quirk/mixers/range.c             | 187 +++++++++++
 7 files changed, 567 insertions(+), 171 deletions(-)
---
base-commit: e5f6eae012fbc6139c1919eaa0451c12347597ee
change-id: 20261209-sound-rfc-5228fc03b540

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

