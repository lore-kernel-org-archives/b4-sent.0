From: Christoph Krapp <achterin@gmail.com>
Date: Mon, 28 Dec 2026 02:42:37 +0100
Subject: [PATCH mt76] wifi: mt76: mt7996: do not queue mac_work on a
 stopped phy
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-b4-mt7996-mac-work-v1-1-7debf1cbb924@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw6CMBBFf4XM2omlMcX6K4bFTJlKNRTT4iMh/
 LstLs/JuXeFLClIhkuzQpJ3yGGOBdpDA26keBMMQ2HQSptW6zPyCaels9bgRA4/c3qgV9wpS8T
 sBcrwmcSH7356hRIb6P82v/gubql/tWPKgpwourGqyMNxr7ftB2VNP7+XAAAA
X-Change-ID: 20261228-b4-mt7996-mac-work-f0b709aabbfe
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798422170; l=2989;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=NmzqyY1WqHdna3Mt+om9EsD1yOtB+PkQf8Lnud0J38g=;
 b=3Iz3M4djeNWDZD91Nc5jY02BhzarcTWhRcqIsSCKVDFeoUaEUCN6jdAOmUXa4Z2lXZU2yED+h
 jIYd8pGoL1RB9Q0+vKQFP/ZTZTUUkyp/r/s7HjKU9rbb7JVFQAHCpex
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7996_reconfig_complete() queues mac_work on every phy, including phys
that are not running. Once queued, mac_work queues itself again at the end
of every run until mt7996_stop_phy() cancels it. But mt7996_stop_phy()
does nothing for a phy that is not running, so there the work is never
cancelled.

When the driver is unloaded after a full chip reset with one band
disabled, the timer of mac_work fires after ieee80211_unregister_hw() has
destroyed the workqueue:

  BUG: KASAN: slab-use-after-free in __queue_work+0x74/0x688
  Read of size 4 at addr ffffff8005f82500 by task swapper/0/0
  Call trace:
   __queue_work+0x74/0x688
   delayed_work_timer_fn+0x38/0x50
   call_timer_fn.isra.0+0x34/0xb8
   __run_timers+0x2e4/0x420
  Freed by task 0:
   kfree+0xdc/0x3d8
   rcu_free_wq+0x4c/0xa4
  workqueue: cannot queue mt7996_mac_work [mt7996e] on wq phy0

Queue the work only on running phys.

Fixes: ace5d3b6b49e ("wifi: mt76: mt7996: improve hardware restart reliability")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the cause and write the fix, reviewed it
and tested it as described below.

Tested on an ASUS RT-BE59 (MT7991AV, PCI ID 14c3:7992) with 2.4 GHz
disabled, using the mt76 driver from this tree (238127baf887) on OpenWrt's
6.18 kernel and mac80211, with small changes to make it build and load
there. Without the fix, one full reset followed by an unload gave the
report above, and five full resets followed by an unload gave only the
"cannot queue" warning. With the fix, five full resets followed by an
unload are clean.

The end of the L1 recovery in mt7996_mac_reset_work() also queues mac_work
on every phy, so that path looks broken as well. I left it unchanged
because I could not trigger an L1 recovery on this device: the firmware
answers the request (UNI_CMD_SER_TRIGGER) with status 0, but never starts
the recovery, also after UNI_CMD_SER_ENABLE and with the recovery mask set
to 0x7f. Does anyone know how to trigger one?
---
 drivers/net/wireless/mediatek/mt76/mt7996/main.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7996/main.c b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
index 27d9c3cea..530607ace 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7996/main.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7996/main.c
@@ -3302,9 +3302,13 @@ mt7996_reconfig_complete(struct ieee80211_hw *hw,
 	struct mt7996_phy *phy;
 
 	ieee80211_wake_queues(hw);
-	mt7996_for_each_phy(dev, phy)
+	mt7996_for_each_phy(dev, phy) {
+		if (!test_bit(MT76_STATE_RUNNING, &phy->mt76->state))
+			continue;
+
 		ieee80211_queue_delayed_work(hw, &phy->mt76->mac_work,
 					     MT7996_WATCHDOG_TIME);
+	}
 }
 
 static int

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261228-b4-mt7996-mac-work-f0b709aabbfe

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

