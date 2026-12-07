From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v6 0/3] ALSA: bebob/oxfw: bound AV/C response walks to the
 response length
Date: Mon, 07 Dec 2026 17:27:15 +0800
Message-Id: <20261207-firewire-avc-bounds-v6-0-7a37a140790e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPR7FmsC/43OPQ7CMAwF4KugzBilv1Am7oEYnMRpgyBBSRtAq
 HcnKQsTYvDwLPvTe7FA3lBg+9WLeYomGGdTaNcrJge0PYFRKbOSl21R8ha08XRPAxglCDdZFaB
 S9basEHVRI0ufN0/aPBb1ePrkMIkzyTFT+UJgIBAerRzyKmQHtPNg6THmg8GE0fnn0ivWGfpdI
 dbAQXWcuoI43+3o0F/RXDbSXVmuEJs/jCYZHReF3lKDslLfxjzPb/PmnIItAQAA
X-Change-ID: 20261206-firewire-avc-bounds-3d4723aaf14a
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Takashi Iwai <tiwai@suse.com>, linux-sound@vger.kernel.org, 
 Maoyi Xie <maoyixie.tju@gmail.com>, Jaroslav Kysela <perex@perex.cz>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635636; l=2148;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=GVpdh3O+t967nr9Qp9nUJLmOGSLsjUoO4p18v3r5oVg=;
 b=UNPfmLKijW2PLkJNztGL60Pi2j4Gaq8U+eTwOiiLwP50S2Lb0GPAwD0ODImzoUbGd6n8oediM
 WaOl51B8+NbCkI+tErZVLb0lGT+Reqaww7+I4isODZXhVZikd96C1bA
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The BeBoB and OXFW drivers walk three AV/C responses by counts that the
device puts into the response. None of the walks is checked against the
length of the response. A count that is too large reads past the
response buffer, or later past a stored copy of the format.

Each patch rejects such a response with -EIO. A complete response is
handled as before. The formats in the Griffin FireWave dump at [1] pass
the new check. I found no such dump of a BeBoB device.

Found with a CodeQL-based static analysis tool that we are developing.
Each case was reproduced in a userspace harness under AddressSanitizer.
Not tested on hardware. Compile-tested with W=1 on next-20261116.

I used an LLM to help write the harnesses and these patches.

Changes in v6:
- Patch 3 checks for AM824 compound in check_and_parse_format() only.
  snd_oxfw_stream_parse_format() no longer repeats that check.

Patches 1 and 2 are unchanged.

v5: https://lore.kernel.org/all/20261206-firewire-avc-bounds-v5-0-90b1f7e5ac3d@gmail.com/
v4: https://lore.kernel.org/all/20261206-firewire-avc-bounds-v4-0-d90e91e0088e@gmail.com/
v3: https://lore.kernel.org/all/20261202070452.732525-1-maoyixie.tju@gmail.com/
v2: https://lore.kernel.org/all/20261130104949.2216908-1-maoyixie.tju@gmail.com/
v1: https://lore.kernel.org/all/20261125121238.1602172-1-maoyixie.tju@gmail.com/

[1] https://lore.kernel.org/all/543FD6AA.5080004@sakamocchi.jp/

---
Maoyi Xie (3):
      ALSA: bebob: bound the channel position walk to the response length
      ALSA: bebob: bound the stream format entries to the response length
      ALSA: oxfw: bound the stream format entries to the response length

 sound/firewire/bebob/bebob.h         |  2 +-
 sound/firewire/bebob/bebob_command.c |  5 +++--
 sound/firewire/bebob/bebob_stream.c  | 19 +++++++++++++++++--
 sound/firewire/oxfw/oxfw-stream.c    | 33 ++++++++++++++++++++++-----------
 4 files changed, 43 insertions(+), 16 deletions(-)
---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261206-firewire-avc-bounds-3d4723aaf14a

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

