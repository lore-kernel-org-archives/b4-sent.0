From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH wireless-next 0/2] wifi: mt7601u: add Access Point (AP)
 mode support
Date: Tue, 08 Dec 2026 17:36:30 +0800
Message-Id: <20261208-mt7601u-ap-mode-v1-0-75b40b6d04c3@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMzQrCMBAGX6Xs2YWkQv15FfGQJl90xaYlm2qh9
 N2NehyGmZUUWaB0blbKeInKmCrYXUP+7tINLKEytabtbGuOPJRDZ+zMbuJhDGBv987FU+x9CFS
 rKSPK8jte6C0ZT6hywlLo+tc69w/48r3Stn0A/ruMRIIAAAA=
X-Change-ID: 20261208-mt7601u-ap-mode-c13aaf9fbcdd
To: Jakub Kicinski <kuba@kernel.org>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796722594; l=1936;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=bgWTPZjYSOQLE5eBLEAZ0xJKXdvKuaFbuNjZFsFaVrw=;
 b=PHRua2Iby/szTaszNPnC0nZmDkO1+Oi05F6PHGKmU1po9Sf2IW6x6ARicC9xqTrsV+PvYVTv7
 GJfzxYdibxcAox0PRVCciEgqMjFYTTVLsf6zVV8hv9YpGwrqnD0TCYm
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
- Kernel: Linux 7.2 (x86_64), compiled cleanly with W=1
- Userspace: hostapd (WPA2-PSK AES-CCMP) + dnsmasq
- Clients: simultaneous Android and iOS clients under sustained traffic

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
Veltos-Core (2):
      wifi: mt7601u: write MT_BEACON_TIME_CFG on TSF enable
      wifi: mt7601u: add Access Point (AP) mode support

 drivers/net/wireless/mediatek/mt7601u/init.c    |   4 +-
 drivers/net/wireless/mediatek/mt7601u/mac.c     | 162 +++++++++++++++++++++++-
 drivers/net/wireless/mediatek/mt7601u/main.c    |  78 +++++++++++-
 drivers/net/wireless/mediatek/mt7601u/mt7601u.h |  17 ++-
 4 files changed, 250 insertions(+), 11 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261208-mt7601u-ap-mode-c13aaf9fbcdd

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

