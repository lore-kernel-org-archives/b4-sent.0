From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH wireless-next v2 0/2] wifi: mt7601u: add Access Point (AP)
 mode support
Date: Sat, 12 Dec 2026 13:22:27 +0800
Message-Id: <20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOyw6CMBREf4Xctde0BUFd+R+GRR8XqZGWtAUxh
 H8XcO1yMjlnZoZIwVKEazZDoNFG690axCED3Ur3ILRmzSCYKLlgZ+xSVTI+oOyx84ZQ81zK5tI
 obQysVB+osdNuvMPbBnpRjOhoSlD/6jioJ+m0WTegtTH58NkfjHzH/o6NHBlWJ1UwVRpW6PzWB
 5+8O3YE9bIsX8AlGODPAAAA
X-Change-ID: 20261208-mt7601u-ap-mode-c13aaf9fbcdd
To: Jakub Kicinski <kuba@kernel.org>
Cc: Felix Fietkau <nbd@nbd.name>, Johannes Berg <johannes@sipsolutions.net>, 
 Kalle Valo <kvalo@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797052949; l=2330;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=63bVI53nKYtkCmMbfVP8IflAL5/v0uM7wn8xpoNyixE=;
 b=5VXcuQeCsb1UWH/0i030+IxzxNgH0DU49YeDYAU8+OLDSmaWaZhsBSbJfJwiEsrh2BgMMwOrd
 E/C6kM35FG8DaRfrEsoilwfuFvAty73CnVSRe1SIasO7+du9cNRe10o
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series enables native single-interface mac80211 Access Point (AP)
mode support for MediaTek/Ralink MT7601U USB Wi-Fi adapters.

Patch 1/2 fixes a long-standing bug in mt7601u_mac_config_tsf(), where
the computed MT_BEACON_TIME_CFG register value was never written back
to hardware when enabling the TSF timer, and selects STA sync mode
(SYNC_MODE = 1) for the existing STA path.

Patch 2/2 implements single-VIF AP mode:
- Exposes BIT(NL80211_IFTYPE_AP) in wiphy->interface_modes.
- Configures free-running AP TSF sync mode (SYNC_MODE = 3) and hardware
  beacon TX in MT_BEACON_TIME_CFG.
- Builds struct mt76_txwi and uploads 4-byte-aligned beacons to
  MT_BEACON_BASE SRAM while suppressing redundant USB writes when the
  beacon payload has not changed.
- Periodically refreshes TIM beacons and drains bounded buffered
  broadcast/multicast frames only while AP stations are associated,
  with race-free work teardown and SRAM TXWI cleanup on disable.

Tested on:
- Hardware: 148f:7601 (ASIC 76010001, MAC 76010500, firmware mt7601u.bin)
- Kernel: Linux 7.2 / 7.3 (x86_64), compiled cleanly with W=1
- Userspace: hostapd (WPA2-PSK AES-CCMP) + dnsmasq
- Clients: up to 4 simultaneous clients (Android, iOS, Windows) under
  sustained multi-GB traffic

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
Changes in v2:
- Document new struct mt7601u_dev fields in kernel-doc (mt7601u.h) to
  resolve kdoc CI warnings.
- Wrap two 81-column lines in mac.c and main.c to stay within 80 columns.
- Include all get_maintainer.pl and blamed_fixes recipients in Cc.
- Link to v1: https://patch.msgid.link/20261208-mt7601u-ap-mode-v1-0-75b40b6d04c3@proton.me

---
Veltos-Core (2):
      wifi: mt7601u: write MT_BEACON_TIME_CFG on TSF enable
      wifi: mt7601u: add Access Point (AP) mode support

 drivers/net/wireless/mediatek/mt7601u/init.c    |   4 +-
 drivers/net/wireless/mediatek/mt7601u/mac.c     | 165 +++++++++++++++++++++++-
 drivers/net/wireless/mediatek/mt7601u/main.c    |  79 +++++++++++-
 drivers/net/wireless/mediatek/mt7601u/mt7601u.h |  25 +++-
 4 files changed, 262 insertions(+), 11 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261208-mt7601u-ap-mode-c13aaf9fbcdd

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

