From: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
Subject: [PATCH 0/2] wifi: mt76: mt7925: fix big-endian CLC parsing crash
Date: Thu, 10 Dec 2026 02:35:56 +0000
Message-Id: <20261210-mt7925-clc-big-endian-v1-0-a902b472a7e3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CMBBA4auQWTtJO4QfvYpxwbQDjNFqWiQkh
 LtTYfkt3lshSVRJcCtWiDJr0k/IsJcC3NiFQVB9NpCh2pI1+J6aK1XoXg5ZB5TgtQtoW1N5Lpm
 pEcjtN0qvy/G9P06nHz/FTf8ZbNsOy+79nHkAAAA=
X-Change-ID: 20261210-mt7925-clc-big-endian-1805db3bb27e
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 stable@vger.kernel.org, Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796870156; l=1568;
 i=hejtmanek.jaroslav@gmail.com; s=20261210; h=from:subject:message-id;
 bh=q8ghYHDt0n77qal7rfOJ/1uu+gz/6s1dtl/7flDRvM8=;
 b=YcE5LbxQubDK7PsmA3t2m3z++qSNjBfweKwFVvCYcfyyMnfkGvmHCtNpR10RUekkBX94bSzkd
 8mDwrTVGhT/BfMhl50U/JF1KoX7UjocaFQkJoLevuQ+24gkA/D2cSwg
X-Developer-Key: i=hejtmanek.jaroslav@gmail.com; a=ed25519;
 pk=p5rgPvgeYNAAuw2frvX16o5zGFzK0FTdr5b0dpzabxs=
X-Endpoint-Received: by B4 Relay for hejtmanek.jaroslav@gmail.com/20261210 with auth_id=1819
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two big-endian bugs in MT7925 CLC firmware table
parsing that cause a kernel oops on big-endian hosts when loading
mt7925e (see openwrt/mt76 issue #1056):

1. struct mt7925_clc_segment::offset and ::len were native u32 instead
   of __le32, so __mt7925_mcu_set_clc() read byte-swapped values and
   passed a huge length and wild offset to skb_put_data().
2. struct mt7925_clc_rule_v2::flag was native u32 and checked against
   BIT(0) in an unbounded while (1) loop in mt7925_regd_be_ctrl().

Split into two patches so patch 1 can be backported independently to
older stable kernels (like 6.12.y) that do not have mt7925_clc_rule_v2.

Tested on a Turris 1.0 (32-bit big-endian PowerPC P2020) with an
MT7925B22M (14c3:7925) PCIe card: modprobe mt7925e with disable_clc=N
and iw reg set GB both work cleanly and register 2.4/5/6 GHz bands.

Signed-off-by: Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>
---
Jaroslav Hejtmanek (2):
      wifi: mt76: mt7925: fix endianness of CLC segment offset and length
      wifi: mt76: mt7925: fix endianness and bounds check in CLC BE control rules

 drivers/net/wireless/mediatek/mt76/mt7925/mcu.c    | 9 ++++++---
 drivers/net/wireless/mediatek/mt76/mt7925/mt7925.h | 6 +++---
 drivers/net/wireless/mediatek/mt76/mt7925/regd.c   | 7 ++++---
 3 files changed, 13 insertions(+), 9 deletions(-)
---
base-commit: 07b9638ec2cb817327f1ef13e1cb1e5e56de743d
change-id: 20261210-mt7925-clc-big-endian-1805db3bb27e

Best regards,
--  
Jaroslav Hejtmanek <hejtmanek.jaroslav@gmail.com>

