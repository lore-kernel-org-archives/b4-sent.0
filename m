From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v7 0/3] ALSA: bebob/oxfw: bound AV/C response walks to the
 response length
Date: Wed, 09 Dec 2026 15:37:09 +0800
Message-Id: <20261209-firewire-avc-bounds-v7-0-f7676b006292@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIACUFGWsC/43OwW7DIAwG4FepOM8VJCQ0PfU9ph0MmIZphQpS1
 qnKuxe6SzVN0w4+/Jb96b+xTMlTZvvNjSUqPvsYalAvG2ZmDEcCb2tmHe9G0fERnE/0WQewGND
 xEmyG3krV9YhOSGT185zI+etDfX37zvmi38ksjWoXGjOBThjM3Fa5OeBigkDXpR3MPi8xfT16F
 dmgvysUCRzsxGkSxPluR4fjCf3H1sQTaxXK8A9jqMbEtXCKBjS9/WmMz4b63RirobBXKCRXtc+
 zsa7rHWoEI/1xAQAA
X-Change-ID: 20261206-firewire-avc-bounds-3d4723aaf14a
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796801829; l=2257;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=2w+qAwOeeHC55LCwghuSw0Y6CrDdbQxZdg7rR2wI+xI=;
 b=Wgbn0Spmtx1/ZG0NvCdh+hH5cP0J0xa/cbA6RqdAFjCd09ccEzqIMRATNr/e8XpAo1/JPhrzr
 JksI4yoqMryBBHQqrMYllb+LP8z2t4yusWfz6CFuXJzWqdQoIpTc8tQ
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

Changes in v7:
- Patch 3 checks the entry types, the rate and the channel counts in
  check_and_parse_format(). snd_oxfw_stream_parse_format() now only
  fills the formation.

Patches 1 and 2 are unchanged.

v6: https://lore.kernel.org/all/20261207-firewire-avc-bounds-v6-0-7a37a140790e@gmail.com/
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

 sound/firewire/bebob/bebob.h         |   2 +-
 sound/firewire/bebob/bebob_command.c |   5 +-
 sound/firewire/bebob/bebob_stream.c  |  19 +++++-
 sound/firewire/oxfw/oxfw-stream.c    | 122 +++++++++++++++++++++--------------
 4 files changed, 96 insertions(+), 52 deletions(-)
---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261206-firewire-avc-bounds-3d4723aaf14a

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

