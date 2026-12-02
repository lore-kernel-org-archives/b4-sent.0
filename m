From: Zichao-xu <xvzichao2333@gmail.com>
Subject: [PATCH RFC 0/3] wifi: mt76: mt7996: fix TX stalls of MLO clients
 that switch links
Date: Wed, 02 Dec 2026 16:52:33 +0900
Message-Id: <20261202-rfc-v1-0-eff86f0bf9e6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEHOD2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKFblJasa5hqZGScYmGRYmJiogRUWVCUmpZZATYlWinIzVkpFiJYXJq
 UlZpcAtKvVFsLAJrEZ2hsAAAA
X-Change-ID: 20261202-rfc-1e223d88d444
To: linux-wireless@vger.kernel.org
Cc: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Zichao-xu <xvzichao2333@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796197954; l=3342;
 i=xvzichao2333@gmail.com; s=20261202; h=from:subject:message-id;
 bh=wR1Az5BxzweA6gGPaecVR3HX7i4kdCrJep0k/XTmHT0=;
 b=64/Xt70ckD20ROyhgFh9Qw15t/zZobhrY8+ISDuMCD0vRSsct2npmuww2BpPtyYpsNtNKl0SP
 kjV4+bIWVy0AA6Jh9eVovMRtmMza+yBCor8G4STxXop9KROckjY+pv1
X-Developer-Key: i=xvzichao2333@gmail.com; a=ed25519;
 pk=4y2PCqVVaZTmU/wzky/gd6WColWnjFznkFN8fXd+GMI=
X-Endpoint-Received: by B4 Relay for xvzichao2333@gmail.com/20261202 with auth_id=1717
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

On a Banana Pi BPI-R4 with the tri-band MT7996 NIC, running a single AP MLD
(2.4 + 5 + 6 GHz links), MLO clients regularly stop receiving anything while
they keep sending: the backlog of the station in mac80211 grows to hundreds
of frames, the head fid of its AC queue in the PLE (hw-queues debugfs) does
not move, and only a disassociation recovers. While the station is stuck,
its backlog can also fill the UDP send buffer of dnsmasq, which breaks DNS
for the whole LAN, as reported in openwrt/mt76 #1195.

Base: openwrt/mt76 master 10be1829 (2026-11-27), firmware build 20260721
(WM/WA/DSP), clients: two phones with 2.4 + 5 GHz MLO links, one of them an
iPhone using eMLSR. Without these patches (and with earlier attempts that
only looked at the PS state) a station got stuck 12 times in 7 days,
detected and recovered by a userspace watchdog that disassociates the
station once its TX counter stops moving with a backlog.

I found two ways for frames to get stuck on a link the client does not
receive on:

1. The data frames of an MLO peer are mapped to a link by TID parity, so
   some of them go to a link the client is not active on (patch 2).
2. When the client moves to another link, frames already queued for the old
   link stay there (patch 3).

In both cases the stuck frames count against MT_MAX_NON_AQL_PKT, which is
shared by all links of the peer, so TX to the peer stops on every link.

The per-link PS state reported through PS_SYNC does not tell which link the
client is on: for these clients it toggles on both links together, also on
the link the client never sends anything on. (mac80211 does not see the PS
state of MLD peers at all, see openwrt/mt76 #1196.) So patch 2 uses the
link of the last unicast RX instead.

Testing so far: with patches 1 and 2 the board ran 21 hours with one stall,
the case fixed by patch 3. Patch 3 has only been running since today, hence
RFC. I will follow up with results after a few days.

Questions for MediaTek:

- Is the firmware expected to keep holding the frames of a link while an
  eMLSR client dozes there but is active on another link? Is there a
  firmware mechanism to move such frames to another link, or to flush the
  queue of one link, that the driver should use instead of patch 3?
- Is the PS state that PS_SYNC reports for an MLD peer meant to be per
  link?
- Is STA_REC_PS_LEAVE valid for any peer on MT7996 firmware, or only for the
  4-address case it is used for today?

---
Zichao-xu (3):
      wifi: mt76: limit non-AQL frames queued for a sleeping station
      wifi: mt76: mt7996: steer MLO data frames to the link the peer is active on
      wifi: mt76: mt7996: wake a link that an MLO peer left with frames queued

 drivers/net/wireless/mediatek/mt76/mt76.h          |   1 +
 drivers/net/wireless/mediatek/mt76/mt7996/mac.c    | 111 +++++++++++++++++++++
 drivers/net/wireless/mediatek/mt76/mt7996/mcu.c    |  68 ++++++++++++-
 drivers/net/wireless/mediatek/mt76/mt7996/mt7996.h |  18 ++++
 drivers/net/wireless/mediatek/mt76/tx.c            |   9 ++
 5 files changed, 204 insertions(+), 3 deletions(-)
---
base: openwrt/mt76 10be1829783cff271f5e81111258387a72b5192b (master, 2026-11-27)
change-id: 20261202-rfc-1e223d88d444

Best regards,
-- 
Zichao-xu <xvzichao2333@gmail.com>

