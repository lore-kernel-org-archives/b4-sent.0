From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH mt76 0/2] wifi: mt76: do not fail a ROC cancel
Date: Fri, 18 Dec 2026 17:44:22 -0500
Message-Id: <20261218-b4-disp-8829d1e7-v1-0-caf25d4010f6@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CMBAFf4Xs2U3YRmnrrxgPQB+wJiLpojEh/
 LtVjzPJzEaGrDA6VxtlvNT0MReQQ0X91M4jWFNhcrVrxEng7shJbeEQXEwCzwExoj15DxEq2ZI
 x6Pu3vNB99Q1d/9ae3Q39+r3Rvn8A/daZuHoAAAA=
X-Change-ID: 20261218-b4-disp-8829d1e7-8e99ea577e11
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Leon Yen <leon.yen@mediatek.com>, 
 Quan Zhou <quan.zhou@mediatek.com>, linux-wireless@vger.kernel.org, 
 Deren Wu <deren.wu@mediatek.com>, Viktor Pashaiev <w.paszajew@gmail.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Ming Yen Hsieh <mingyen.hsieh@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797633862; l=2970;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=uEN68/tz9YxEog/+yVJu+wT1TfwSgEWCJDQB6iXZs9k=;
 b=p2DYSfeRbDArzF13172cLP5m+C0G4CxqVBWnbksVC9peXx8nNAo5SgdW0XktO0CUX0EJazXud
 FtHPp3ugqDCDOb8jlqyqTrPftbgy9VT1YocV3jZpuTjUAHvlCjf87EL
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cancel_remain_on_channel ops of mt7921, mt7925 and mt7615 drop the
driver's ROC state, then return the error from the firmware abort
command. On an error, ieee80211_cancel_roc() hits its WARN_ON_ONCE and
keeps the ROC on its list. mt76 does not report the end of that ROC
later. The next scan on the wiphy is then deferred: it is accepted but
never ends. Later scans get -EBUSY. The ROC ends when its interface
goes down, when the system suspends, or when a second cancel comes.

f04bac59c8c6 made mt792x report the end of a ROC that the driver drops
on its own. A ROC that mac80211 cancels gets no report. As
a5d0fd9d9799 puts it, "ieee80211_cancel_roc() ends the ROC itself".
That holds only when the op returns 0.

  1/2  mt7921 and mt7925: send the abort and return 0 whatever it
       returns. Its notes have the mt7921u results, before and after
  2/2  the same change for mt7615, whose ROC ops exist only with the
       MT7663 offload firmware. By inspection, not run

2/2 has no Cc: stable because no part of it was run.

Other cancel ops already return 0. mt76_cancel_remain_on_channel(),
used by mt7996, always does. iwl_mld_cancel_roc() in iwlwifi logs a
failed command and returns 0.

Viktor Pashaiev's patch [1], for a deadlock on disconnect, makes
mt7921_abort_roc() and mt7925_abort_roc() return 0 once MT76_REMOVED
is set. A failed command transfer does not set that flag, so his
patch does not change this case. 1/2's notes have a run with his
mt7921 hunk. His patch and this series change different functions.

Tested on a software model of the MT7921U (raw_gadget on dummy_hcd),
under KASAN and lockdep. The kernel is 7.4-rc7, built from mainline at
93204efc930b with its own cfg80211 and mac80211. I built the mt7921u
modules from the mt76 tree (github.com/nbd168/wireless, branch mt76) at
5b05cc15b1f4, with and without the series. A modified dummy_hcd makes
the abort fail with -EPROTO. Before the series, the cancel returns
-EPROTO and the WARNING fires. The next scan never ends, and the one
after it gets -EBUSY. With the series, the cancel returns 0, and the
scans work.

Not tested: a real adapter, PCIe, SDIO, suspend, mt7925 and mt7615.
W=1 and sparse on the whole mt76 directory, mt7925 and mt7615
included, print no warning with or without the series.

[1] https://lore.kernel.org/all/20260927180415.1498019-1-w.paszajew@gmail.com/

---
Bryam Vargas (2):
      wifi: mt76: mt7921, mt7925: do not fail a ROC cancel
      wifi: mt76: mt7615: do not fail a ROC cancel

 drivers/net/wireless/mediatek/mt76/mt7615/main.c | 8 +++++---
 drivers/net/wireless/mediatek/mt76/mt7921/main.c | 6 +++++-
 drivers/net/wireless/mediatek/mt76/mt7925/main.c | 7 ++++++-
 3 files changed, 16 insertions(+), 5 deletions(-)
---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261218-b4-disp-8829d1e7-8e99ea577e11

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

