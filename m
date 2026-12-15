From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH mt76 0/2] wifi: mt76: mt7921: check the length of two
 firmware events
Date: Tue, 15 Dec 2026 13:10:16 +0800
Message-Id: <20261215-mt7921-event-len-v1-0-6e0a5dcb5277@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALjLIGsC/2WMwQrCMBBEf6Xs2YUmhRb9FfGwiRMb0SjZWITSf
 zfRo8eZefNWUuQIpUO3UsYSNT5SDWbXkZ8lXcDxXDPZ3o7GmoHvZdpbw1iQCt+Q2AcRmUyPMHi
 qt2dGiO+v8kiVHun0a/XlrvCl2RrnRMEuS/Jzq/68badt+wCdgGvpogAAAA==
X-Change-ID: 20261213-mt7921-event-len-cfaaa710ef3c
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Sean Wang <sean.wang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797311417; l=1003;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=3AVKiFBzo5Ndh+9hcW6xe+DVfUhXlM79qTbY+eijQGM=;
 b=Mgr3swel/Odm8e2ogeIQYU5SqKF78QUvCz58bVTJJ0Nwh8gxYgGm1izqmxtn2aZO6NCq0iQju
 dwUGbtS4k74DUwSATbFrtlO3LA9vMOzI1kf9A/rsWLTHEdtWoHqxzcz
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two mt7921 firmware event handlers read past the end of a short event.
The patches are independent.

Patch 1 fixes a bug found with a CodeQL-based static analysis tool that
we are developing. I noticed the bug in patch 2 during an LLM-assisted
review of another report from that tool. Each case was reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.
Compile-tested with W=1 on the mt76 tree.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (2):
      wifi: mt76: mt7921: check each TX free entry against the event length
      wifi: mt76: mt7921: validate scan done event length

 drivers/net/wireless/mediatek/mt76/mt7921/mac.c  | 7 ++++++-
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 7 ++++---
 2 files changed, 10 insertions(+), 4 deletions(-)
---
base-commit: 7213ecd92918a5624ace604ea462e68821a5975b
change-id: 20261213-mt7921-event-len-cfaaa710ef3c

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

