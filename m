From: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
Date: Wed, 09 Dec 2026 12:34:47 +0800
Subject: [PATCH RFC 3/3] ALSA: docs: document the mixer_range USB audio
 parameter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sound-rfc-v1-3-da82e842da35@linux.dev>
References: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
In-Reply-To: <20261209-sound-rfc-v1-0-da82e842da35@linux.dev>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-doc@vger.kernel.org, zhanjun@uniontech.com, kernel@uniontech.com, 
 Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796790887; l=2739;
 i=cryolitia.pukngae@linux.dev; s=20260401; h=from:subject:message-id;
 bh=mvOjL8y2BSOgJB7NRW6bncPASD/5nlQfBVLnMIQVT3E=;
 b=WYxHFJCdQjNwmXfx9a/5myBtBcuZeZzTMO2dzrZNAsjDdmlg8AJapmz8dy9DYiYrdDXZ04kYa
 qRGTuKqOCnMAlloOpYtfHuPuugk3TUCbMQI1Hc7/82lMgr6EUvmJyv8
X-Developer-Key: i=cryolitia.pukngae@linux.dev; a=ed25519;
 pk=kF6wBkp7j9167keuk8Q9RvPgMRPuHlJztbLy0vbJ3K0=
X-Endpoint-Received: by B4 Relay for cryolitia.pukngae@linux.dev/20260401 with auth_id=712
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the rule format, control matching and USB volume units of the
mixer_range module parameter. Provide an example and explain how the
override interacts with the built-in range and minimum-mute quirks.

Assisted-by: Codex:gpt-6.2
Signed-off-by: Cryolitia PukNgae <cryolitia.pukngae@linux.dev>
---
 Documentation/sound/alsa-configuration.rst | 29 +++++++++++++++++++++++++++++
 1 file changed, 29 insertions(+)

diff --git a/Documentation/sound/alsa-configuration.rst b/Documentation/sound/alsa-configuration.rst
index 689eccf6a592..0dbc7f5f1d47 100644
--- a/Documentation/sound/alsa-configuration.rst
+++ b/Documentation/sound/alsa-configuration.rst
@@ -2296,6 +2296,35 @@ skip_validation
     The option is used to ignore the validation errors with the hexdump
     of the unit descriptor instead of a driver probe error, so that we
     can check its details.
+mixer_range
+    Override the raw mixer volume range of a USB Audio Feature Unit.
+    This can be used for devices whose reported volume range includes
+    settings that mute the output instead of attenuating it.
+
+    The option accepts up to 32 comma-separated entries in the format
+    ``VID:PID:IFACE:UNIT:min=VALUE``.  The vendor and product IDs are
+    hexadecimal numbers; the AudioControl interface number, Feature Unit
+    ID and value are decimal numbers.  The IDs can be obtained from
+    ``/proc/asound/card*/usbmixer``.  The value is in USB Audio volume
+    units (1/256 dB), not ALSA mixer steps or percentages.
+
+    For example, ``mixer_range=3302:12c5:0:16:min=-14464`` sets the
+    minimum volume of Feature Unit 16 on AudioControl interface 0 of the
+    device 3302:12c5 to -56.5 dB.  It applies to the master and/or
+    per-channel volume controls of that unit, but not to other controls.
+
+    The last matching entry takes precedence over earlier entries and
+    built-in range quirks.  The requested minimum must be at least the
+    reported minimum, below both the reported and effective maximums,
+    and aligned with the mixer resolution.  An invalid minimum is ignored
+    with a warning.  Malformed entries are rejected when parsing the
+    module parameter.
+    Device-specific dB mappings and the minimum-mute quirk flags remain
+    in effect; if a minimum-mute flag applies, the overridden minimum
+    still represents mute, not the lowest audible volume.
+
+    This option can only be set when loading the module or with
+    ``snd_usb_audio.mixer_range=...`` on the kernel command line.
 quirk_flags
     The option provides a refined and flexible control for applying quirk
     flags.  It allows to specify the quirk flags for each device, and can

-- 
2.56.1

