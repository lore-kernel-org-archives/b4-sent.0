From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/2] wifi: mt76: do not fail a scheduled scan stop
Date: Fri, 18 Dec 2026 02:34:54 -0500
Message-Id: <20261218-b4-disp-4fdc6d7c-v1-0-1cd87a461e15@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqDMAwAf0XyvMDaSaP+ytiDNqnLYCqNGwPx3
 9fNxzu428Akqxh01QZZ3mo6TwXcqYJ476dRULkw+LMPzrsGhxpZbcE6cQxMEYmS40tLvml7KNm
 SJennv7zCc6UAt8Paa3hIXH832PcvKXCZzHoAAAA=
X-Change-ID: 20261218-b4-disp-4fdc6d7c-77f1d397289a
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Leon Yen <leon.yen@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Soul Huang <Soul.Huang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Nelson Yu <nelson.yu@mediatek.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Matthias Brugger <matthias.bgg@gmail.com>, Rong Yan <rong.yan@mediatek.com>, 
 linux-wireless@vger.kernel.org, Deren Wu <deren.wu@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, Hao Zhang <hao.zhang@mediatek.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, Sean Wang <sean.wang@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797579294; l=3702;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=ULbk1vyaPlt7lZeyX6zkLw6ExmjbNtyHGcGYcoTPDdk=;
 b=SohDlylhx5FxjoCknrTR0fDtBd03TlCOVMYQEgK0dSPxCkAcbBGEJRzHJdLQ+vj05pYKRorNH
 wNGpaQx5xpLCHeAQsySkTO2V3xC1kSITtvm3QO1wPd4E4WZ0+69SB3i
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The scheduled scan stop ops of mt7921, mt7925 and mt7615 return the
error from their MCU command. After an error, cfg80211 sends no stopped
event and keeps the scheduled scan request, and mac80211 keeps its
pointer to the interface. 37e3308cb2b6 let the op return an error "to
solve races with sched_scan_stop", so that cfg80211 does not send the
event. cfg80211 and mac80211 keep their state until the stop is
reported or a later stop works. mt76 never reports a stop.

On the mt76 tree at 5b05cc15b1f4, the runs in 1/2 show:

  - when the interface is closed, the WARN_ON at
    net/wireless/core.c:1905 (cfg80211_netdev_notifier_call). Seen
    with the device unplugged, with its bus hung, with -EPROTO on the
    command endpoint, and on mt7925u with a stop command that gets no
    answer
  - no new scheduled scan: the next sched_start fails with
    -EINPROGRESS
  - a read of freed memory. The interface is deleted while mac80211
    still points to it. A stop requested on another interface of the
    same wiphy then reads it:
    "BUG: KASAN: use-after-free in ieee80211_request_sched_scan_stop"

Setting up the read needs CAP_NET_ADMIN and a stop that fails while
the device stays bound. After an unplug or a USB reset the wiphy is
gone, and the read cannot follow. By inspection, not run: once the
request and the pointer are stale, other code reads through them too.
ieee80211_scan_rx() reads through the pointer for a received probe
response, and nl80211_prep_sched_scan_msg() reads through the request
for a results event.

  1/2  mt7921 and mt7925: send the stop command and return 0
       whatever it returns. Its notes have the before and after
       results
  2/2  the same change for mt7615, whose stop op runs only on the
       MT7663 with its offload firmware. By inspection: I have no
       software model of that device. Built, not run

Other drivers already do this. brcmfmac, wil6210, mwifiex, wlcore and
ath6kl never return an error from their stop command. iwlmvm returns 0
for a device that is off. That return came in with 90ea15c1148b, for
RFKILL; that commit's message describes a warning and the same refusal
of a new scan.

The kernel-doc of sched_scan_stop in include/net/cfg80211.h says that
the op "must stop the scheduled scan" before it returns. With the
series, the op also returns 0 when a device that still works did not
get the command. 1/2's notes say what happens then.

The series changes only mt76. cfg80211 and mac80211 still keep the
request and the pointer after any driver's stop op returns an error.

Tested with software models of the MT7921U and the MT7925U (raw_gadget
on dummy_hcd), under KASAN and lockdep. I built the mt76 directory of
the mt76 tree (github.com/nbd168/wireless, branch mt76) at
5b05cc15b1f4 as modules, with and without the patches, for a 7.4-rc5
kernel made from wireless-next at cf8d283d5db6. cfg80211 and mac80211
are from wireless-next. W=1 and sparse on the mt76 directory print no
warning with or without the patches.

Not tested: a real adapter, PCIe, SDIO, mt7615 and mt7663.

---
Bryam Vargas (2):
      wifi: mt76: mt7921, mt7925: do not fail a scheduled scan stop
      wifi: mt76: mt7615: do not fail a scheduled scan stop

 drivers/net/wireless/mediatek/mt76/mt7615/main.c | 8 +++++---
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 8 +++++---
 drivers/net/wireless/mediatek/mt76/mt7925/main.c | 8 +++++---
 3 files changed, 15 insertions(+), 9 deletions(-)
---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261218-b4-disp-4fdc6d7c-77f1d397289a

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

