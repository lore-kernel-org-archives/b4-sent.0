From: Christoph Krapp <achterin@gmail.com>
Subject: [PATCH mt76 0/3] wifi: mt76: fix the per-band LEDs of mt7996
Date: Mon, 28 Dec 2026 05:15:34 +0100
Message-Id: <20261228-b4-mt7996-leds-v1-0-7d7a60b68ab3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7WAbJNN4FXGRSUYb0SiZKkLp3
 U3q8j3e/wuolCQKx26BIp+k6ZkrDLsOwuTzVTDFymB6YwdjRuQDPmZyzuJdoqIjonHwPbEhqKN
 XkUv6bocnqKGF89/qm28S5vbVOvYqyMXnMDWVOe63el1/xLO6+5MAAAA=
X-Change-ID: 20261228-b4-mt7996-leds-977781a07b27
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, Petr Wozniak <petr.wozniak@gmail.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798431344; l=2575;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=ju+hgAW31mKjYeAvXCMW+cG44odN9gxYY1bYnzxbpJA=;
 b=LItgATvraa36Uqiv3iEXOLa+tFjnnTNpq9G2ln6/56TL5VSO+wDmytgsban/nnjrcPArUacQ6
 FNAHOoDSI8LCwqwG5G/HG9ckL/Xm2BaLT+0mTIDjC4tikRFqWtV6h3r
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since mt7996 uses a single wiphy for all bands, only the 2.4 GHz LED is
registered, and it stays lit when 2.4 GHz is disabled while another band is
up.

Patch 1 turns off the LED of a stopped band. It does not depend on the
other two.
Patch 2 registers the LEDs of all bands sharing a wiphy together.
Patch 3 sets the LED callbacks for every band. It is patch 2 of Petr
Wozniak's series [1], unchanged.

This replaces Petr's series. Its first patch also changes devices with one
wiphy per band, such as mt7915 with DBDC: the LED of the second band gets
the trigger of the first one. Its second patch leaves the LEDs of the
additional bands registered when the driver is unloaded or the probe fails,
which leads to a use-after-free. I reproduced both in QEMU with a small
fake driver on top of the mt76 core.

The LEDs of the additional bands are named like the hwmon and cooling
devices of mt7996, e.g. mt76-phy0.1. The LED of the first band keeps its
name, so that existing configurations continue to work. I am open to other
names.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992) with 2.4 and 5 GHz,
using the mt76 driver from this tree (238127baf887) on OpenWrt's 6.18
kernel and mac80211, with small changes to make it build and load there:

  bands up     2.4 GHz LED    5 GHz LED
  both         on             on
  5 GHz        off            on
  2.4 GHz      on             off

Unloading the driver with both LEDs registered left no LED behind and gave
no KASAN report.

Three bands on one wiphy, one wiphy per band, led-active-low and the error
paths were only tested in QEMU with the fake driver.

I noticed the problem while testing the LEDs of my OpenWrt port for this
device. I used an LLM (Claude) to find the causes and write patches 1 and
2, reviewed them and tested them as described above.

[1] https://lore.kernel.org/linux-wireless/20260714102615.2943-1-petr.wozniak@gmail.com/

---
Christoph Krapp (2):
      wifi: mt76: mt7996: turn off the LED of a stopped band
      wifi: mt76: register the LEDs of all bands sharing a wiphy together

Petr Wozniak (1):
      wifi: mt76: mt7996: register a LED classdev for every band

 drivers/net/wireless/mediatek/mt76/mac80211.c    | 73 ++++++++++++++++++------
 drivers/net/wireless/mediatek/mt76/mt7996/init.c | 29 ++++++++--
 2 files changed, 80 insertions(+), 22 deletions(-)
---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261228-b4-mt7996-leds-977781a07b27

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

