From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v4 0/3] ALSA: bebob/oxfw: bound AV/C response walks to the
 response length
Date: Sun, 06 Dec 2026 01:14:02 +0800
Message-Id: <20261206-firewire-avc-bounds-v4-0-d90e91e0088e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFpGFGsC/yWMwQqDMBBEf0X23AWNwUJ/pfSwSTY1PSRlV60g/
 nuT9jCHN8y8A5QlscKtO0B4S5pKrmAvHfiZ8pMxhcpgejMNpp8wJuFPDdLm0ZU1B8Ux2KsZieJ
 gCerzLRzT/rPeH3/W1b3YL03VFo6U0QllP7dKmwdjEcy8L3CeX4psMziYAAAA
X-Change-ID: 20261206-firewire-avc-bounds-3d4723aaf14a
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490842; l=2031;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=DeOWxSSU1eQwU82VyOAUbNK/dSi9vRIm4ggdPm5C8CE=;
 b=b1hRum49zOwTp91TG78rp84P4SalB6Y44eJ2on8dRWjxnTZC3YAUenMMnSvxk/n5bDVmmO0QZ
 rZWhiB2Z19kBXE3PE6zHRA5cXFmgYyp/fqeX0xqsjXRW44C5kUEBpMA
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

Changes in v4:
- Patch 3 replaces patches 3 and 4 of v3. It splits the oxfw format
  parser in two, as Takashi Sakamoto suggested. One parser checks the
  responses from the unit. The other parses the cached formats.
- Patches 1 and 2 are unchanged.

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
 sound/firewire/bebob/bebob_command.c |  5 ++--
 sound/firewire/bebob/bebob_stream.c  | 15 ++++++++++--
 sound/firewire/oxfw/oxfw-stream.c    | 47 ++++++++++++++++++++++++++++++++----
 4 files changed, 59 insertions(+), 10 deletions(-)
---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261206-firewire-avc-bounds-3d4723aaf14a

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

