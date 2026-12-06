From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v5 0/3] ALSA: bebob/oxfw: bound AV/C response walks to the
 response length
Date: Sun, 06 Dec 2026 18:30:54 +0800
Message-Id: <20261206-firewire-avc-bounds-v5-0-90b1f7e5ac3d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAF45FWsC/32OQQ7CIBBFr9KwdgylWFtX3sN0QWFoMQoGWqxpe
 neh7l3M4k3+f/krCegNBnIpVuIxmmCcTXA6FESOwg4IRiUmjLK6ZLQGbTy+04GIEno3WxWgUvz
 MKiF0yQVJzZdHbZbdeut+HOb+jnLKqpzoRUDovbByzK+QPaCdB4vLlAOjCZPzn31X5Fn0f0LkQ
 EG1FNsSKW0avA5PYR5H6Z6k27btCwoK8njpAAAA
X-Change-ID: 20261206-firewire-avc-bounds-3d4723aaf14a
To: Takashi Sakamoto <o-takashi@sakamocchi.jp>, 
 Clemens Ladisch <clemens@ladisch.de>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, Takashi Iwai <tiwai@suse.com>, 
 Jaroslav Kysela <perex@perex.cz>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796553054; l=2048;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=yKLTfhy9YkSDK3xc8hxTOdr3JKDQy6hnSekEFTWeaHk=;
 b=pKyEdnZMc9kK0a+u4I9O8PDlJp0PtvKRXweZ4nJqGMeBfZVnW3t1knzk/EvWYi2EqRCcpERpl
 TXeolFfsWwVDvxfP8vHDarQNajDazehCC9DPVS61F65xn2UtfQzoEFD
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

Changes in v5, both from the Sashiko review:
- Patch 2 checks the length before it reads the header.
- Patch 3 keeps one parser and checks the length in a wrapper.

Patch 1 is unchanged.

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
 sound/firewire/oxfw/oxfw-stream.c    | 18 +++++++++++++++---
 4 files changed, 36 insertions(+), 8 deletions(-)
---
base-commit: 9cef9067672e1bdd71b397264d03515ffed099f7
change-id: 20261206-firewire-avc-bounds-3d4723aaf14a

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

