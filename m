From: Veltos-Core <veltoscore@proton.me>
Subject: [PATCH wireless-next v4 0/2] wifi: mt7601u: add Access Point (AP)
 mode support
Date: Thu, 24 Dec 2026 16:12:04 +0800
Message-Id: <20261224-mt7601u-ap-mode-v4-0-737ce73381dd@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOyw7CIBAF0F8xrMXAQB+68j+MCx5TxdjSAFZN0
 38X66bRuLyZnHtnJBGDw0h2q5EEHFx0vstBrlfEnFV3QupszgQYlBxYTdtUlYzfqOpp6y1Sw4V
 SzbbRxlqSVR+wcY+58UDuLuAVY6QdPhI5fs7xpi9o0rv1Dc4uJh+e8wcDn9nfsYFTRqtCS6ZLy
 6QR+z745LtNi3P7AAvP4ddD9gJQWoCmFqC/vVh4kL9eZF8XWHFVcyErtvTTNL0AG6U3ZE8BAAA
 =
X-Change-ID: 20261208-mt7601u-ap-mode-c13aaf9fbcdd
To: Jakub Kicinski <kuba@kernel.org>
Cc: Felix Fietkau <nbd@nbd.name>, Johannes Berg <johannes@sipsolutions.net>, 
 Kalle Valo <kvalo@kernel.org>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-wireless@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Veltos-Core <veltoscore@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798099925; l=5128;
 i=veltoscore@proton.me; s=20261208; h=from:subject:message-id;
 bh=HDbdInjHtHYrxmHl5hXztB2Yey8mItDDhuuitEjou3A=;
 b=1qsb3epWi+nqs7qKEEaaTn0XjV+eDqy8OEPPKdNyEVhPdNWXh3ItsKeB5DOcKfWSOyOo0wIV+
 0aEZx7K6mtWA6RLgiMQg8eMho4VaioH944IC2b3YWyweITD/jEd1mSz
X-Developer-Key: i=veltoscore@proton.me; a=ed25519;
 pk=eVwJgZqZkdElt45bqpJ//w9AtRhTrkiLwaeIzeV08QM=
X-Endpoint-Received: by B4 Relay for veltoscore@proton.me/20261208 with auth_id=1796
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series enables native single-interface mac80211 Access Point (AP)
mode support for MediaTek/Ralink MT7601U USB Wi-Fi adapters.

Patch 1/2 fixes a long-standing bug in mt7601u_mac_config_tsf(), where
the computed MT_BEACON_TIME_CFG register value was never written back
to hardware when enabling the TSF timer, selects STA sync mode
(SYNC_MODE = 1), clamps the beacon interval to the 16-bit 1/16 TU
register limit (4095 TU), and prevents BSS_CHANGED_BEACON_INT from
re-enabling TSF on unassociated STA interfaces.

Patch 2/2 implements single-VIF AP mode:
- Exposes BIT(NL80211_IFTYPE_AP) in wiphy->interface_modes.
- Programs MT_MAC_BSSID_DW0/DW1 for AP interfaces and configures
  free-running AP TSF sync mode (SYNC_MODE = 3) and hardware beacon TX
  in MT_BEACON_TIME_CFG.
- Builds struct mt76_txwi and uploads 4-byte-aligned beacon templates
  to MT_BEACON_BASE SRAM using a raw endian-safe MCU burst write while
  suppressing redundant USB writes when beacon content is unchanged.
- Updates TIM beacons on demand via .set_tim using
  ieee80211_beacon_get_template() instead of periodic USB polling, with
  race-free work teardown and SRAM TXWI cleanup on disable.
- Sets MT_TXWI_FLAGS_TS on outgoing Probe Response and Beacon frames
  and routes software-encrypted frames (such as AP_VLAN group traffic)
  through the keyless monitor WCID to avoid hardware double encryption.

Tested on:
- Hardware: 148f:7601 (ASIC 76010001, MAC 76010500, firmware mt7601u.bin)
- Kernel: Linux 7.2 / 7.3 (x86_64), compiled cleanly with W=1
- Userspace: hostapd (WPA2-PSK AES-CCMP) + dnsmasq
- Clients: up to 4 simultaneous clients (Android, iOS, Windows) under
  sustained multi-GB traffic

Signed-off-by: Veltos-Core <veltoscore@proton.me>
---
Changes in v4:
- Patch 2/2: capture info->control.hw_key before writing
  info->status.status_driver_data[0] (they alias in the tx_info union on
  64-bit) and unconditionally route protected frames without hw_key to
  dev->mon_wcid to eliminate the unlocked wcid->hw_key_idx TOCTOU race.
- Patch 2/2: restore MT_BEACON_TIME_CFG_BEACON_TX after transient
  mt7601u_burst_write_raw() errors during live beacon/TIM updates while
  leaving last_beacon_len cleared for retry.
- Patch 2/2: set dev->ap_vif and dev->ap_beacon_enabled before uploading
  the beacon in mt7601u_mac_set_beacon_enable() (restoring previous state
  on failure) so concurrent mt7601u_set_tim() updates are not dropped.
- Patch 2/2: track AP mode via dev->ap_mode, skip STA-only
  mt7601u_agc_tune() and RX avg_rssi updates in AP mode, and reset BBP
  R66 to the sensitive AP baseline via mt7601u_agc_reset_ap().
- Link to v3: https://patch.msgid.link/20261224-mt7601u-ap-mode-v3-0-85e71a813470@proton.me

Changes in v3:
- Patch 1/2: guard BSS_CHANGED_BEACON_INT on non-zero BSSID and positive
  beacon_int so unassociated STA interfaces do not re-enable TSF after
  suspend/resume; reject interval <= 0, clamp interval to 4095 TU
  (MT_BEACON_TIME_CFG_INTVAL limit), and skip writes on ~0U USB read
  errors.
- Patch 2/2: replace periodic 100 ms ap_beacon_work polling and dead
  ieee80211_get_buffered_bc() loop with event-driven .set_tim using
  ieee80211_beacon_get_template() (keeping dtim_count stable and
  avoiding TBTT drift, USB contention, and direct mt7601u_tx() calls).
- Patch 2/2: add endian-safe mt7601u_burst_write_raw() returning USB/MCU
  errors, check ~0U register reads, update last_beacon_len only after
  successful SRAM writes, and abort beacon TX enable if initial beacon
  upload fails.
- Patch 2/2: program MT_MAC_BSSID_DW0/DW1 for AP interfaces, set
  MT_TXWI_FLAGS_TS on Probe Response frames, zero-allocate mon_wcid, and
  route software-encrypted protected frames (including AP_VLAN group
  traffic) through mon_wcid to prevent hardware double encryption.
- Link to v2: https://patch.msgid.link/20261212-mt7601u-ap-mode-v2-0-32e4d22f832b@proton.me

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

 drivers/net/wireless/mediatek/mt7601u/init.c    |  12 +-
 drivers/net/wireless/mediatek/mt7601u/mac.c     | 190 +++++++++++++++++++++++-
 drivers/net/wireless/mediatek/mt7601u/main.c    |  83 ++++++++++-
 drivers/net/wireless/mediatek/mt7601u/mcu.c     |  38 +++++
 drivers/net/wireless/mediatek/mt7601u/mt7601u.h |  26 +++-
 drivers/net/wireless/mediatek/mt7601u/phy.c     |  10 +-
 drivers/net/wireless/mediatek/mt7601u/tx.c      |  24 ++-
 7 files changed, 362 insertions(+), 21 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261208-mt7601u-ap-mode-c13aaf9fbcdd

Best regards,
--  
Veltos-Core <veltoscore@proton.me>

