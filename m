From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Subject: [PATCH 0/2] ALSA: usb-audio: Fix mixer range validation and
 diagnostics
Date: Sat, 19 Dec 2026 15:16:33 +0800
Message-Id: <20261219-sound-v1-0-958a8bdf2fdd@linux.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ5AMBCF4avIrDXRWUi5iljQThmLkg4iadxds
 fyS/70EQpFJoC0SRDpZeA0ZuizAzkOYSLHLBqyw1qgbJesRnKqs9w0ZdAYN5HaL5Pn6frr+txz
 jQnZ/x3DfDz1m6ddpAAAA
X-Change-ID: 20261219-sound-0cff9e82d828
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-sound@vger.kernel.org, 
 linux-doc@vger.kernel.org, Takashi Iwai <tiwai@suse.de>, 
 zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797664775; l=1585;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=DmLo4Nd1O0ElfFGX/XKEG8PLR841Gk+xdY8/jFVOZ8I=;
 b=lVrGlnwXlVP4tpOPp8eHNwqwqG7hZF74are2wE9ChvavV8clVMa1sL+xSZgFTULWMYem0EqVR
 9IAOt0gViSoC0yNKrEMgsR6U0p5dEhX44k9+tZlBr88quQvgOJt/UN9
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These are the incremental fixes for the two issues Sashiko reported
on the v4 mixer_range series [1] in sound/for-next.

The first patch checks the requested minimum against the range left
by the device-specific quirks. A valid override replaces the entire
static table entry. This preserves the ESS Asus DAC correction while
allowing users to test values below the ECHO-A mute threshold.

The second patch defers reporting bogus dB values and the effects of
Feature Unit quirks until the final range is known. Feature Unit
quirks still run before range selection. We cannot discard a control
at that point because the static table may repair its range.

USB probing and mixer value initialization remain unchanged, including
recovery from a sticky GET_CUR.

Codex assisted with the implementation, regression tests and patch
descriptions.

[1] https://lore.kernel.org/all/sashiko-outbox-267756@kernel.org/

Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
Cryolitia PukNgae (2):
      ALSA: usb-audio: Validate mixer overrides before static range quirks
      ALSA: usb-audio: Defer Feature Unit range diagnostics

 Documentation/sound/alsa-configuration.rst |  15 +++--
 sound/usb/mixer.c                          | 102 +++++++++++++++++------------
 sound/usb/mixer_quirks.c                   |  31 ++-------
 3 files changed, 76 insertions(+), 72 deletions(-)
---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261219-sound-0cff9e82d828

Best regards,
--  
Cryolitia PukNgae <cryolitia.pukngae@linux.dev>

