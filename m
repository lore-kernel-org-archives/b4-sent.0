From: Christoph Krapp <achterin@gmail.com>
Date: Wed, 30 Dec 2026 16:13:55 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: clean up after a failed hardware
 init
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-mt7915-failed-init-v1-1-182c14653184@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LM2omAEVOvYrqAYbBjFA2gMWl6d
 6Eu38v7f4HCWbjAeVgg80eKPFMDvRuAZpeujBIag1HGanNQ+KinUR8xOrlzQElSkRSN1gYVPRO
 04StzlO92eoHWW5j+trz9jan2v955Vxh9donmrpIP+61e1x+u3fDYlwAAAA==
X-Change-ID: 20261230-mt7915-failed-init-c0c966d0fbec
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798643635; l=4906;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=YUISkJQnYnlLKDrlppztLkVNQFowa3fpJMWH/6bADi4=;
 b=GJ1tEae8yZ2NG5axiR0PpCgnl1Ce3frcXXC7EQqL7LPZL6/DM8gDAYiJz9neLAkh4hI+WyXmH
 xXKhwfW62ZzCdXmLW+rub2C1ZGPWH32lrX5RYVxEkcTH4cPOqIHkEp2
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When loading the firmware, reading the EEPROM, applying the group
calibration or setting up the global station entry fails,
mt7915_init_hardware() returns without undoing mt7915_dma_init(). The
probe fails, but the RX buffers, the dummy netdevs and the NAPI threads
stay allocated until the next reboot. The NAPI instances are part of the
device structure, which is freed.

Call mt7915_stop_hardware() in this case, like mt7996 does. Move the
function above its new caller, without changing it.

Fixes: e57b7901469f ("mt76: add mac80211 driver for MT7915 PCIe-based chipsets")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the bug and to write the fix and the test
script. I reviewed the patch. All tests ran on my router.

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there. I made the probe
fail at each of the four steps, several times in a row:

                          failed    free memory  NAPI threads  kmemleak
                          probes    per probe    left behind   reports
  without the fix
    firmware              3         -8.6 MiB     15            11
    EEPROM                2         -9.6 MiB     10            10
    group calibration     2         -9.0 MiB     10            7
    global station entry  2         -10.1 MiB    10            8
  with the fix
    firmware              15        no loss      0             0
    EEPROM                6         no loss      0             0
    group calibration     6         no loss      0             0
    global station entry  6         no loss      0             0

For the firmware, I replaced the WM firmware file with an empty one. For
the other steps, I used a debug change that returns -EIO after the step.
My router has no group calibration data, so there the calibration itself
did not run, only its error path.

Free memory varies by a few MiB between runs, also when the probe works.
"No loss" means that the difference was within that variation. With the
fix, kmemleak no longer reports any leaks. It does not track the pages
used for the RX buffers, so those only show up in the free memory. At
the end of each test run, the driver loaded normally again.

Errors inside mt7915_dma_init() are not handled by this patch.
---
 drivers/net/wireless/mediatek/mt76/mt7915/init.c | 51 ++++++++++++++----------
 1 file changed, 30 insertions(+), 21 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/init.c b/drivers/net/wireless/mediatek/mt76/mt7915/init.c
index 4b3bf2648d3d..a8ac1557d2a8 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/init.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/init.c
@@ -884,6 +884,23 @@ int mt7915_global_wcid_init(struct mt7915_dev *dev)
 	return 0;
 }
 
+static void mt7915_stop_hardware(struct mt7915_dev *dev)
+{
+	int i;
+
+	mt76_for_each_q_rx(&dev->mt76, i) {
+		if (!mt76_queue_is_wed_rro(&dev->mt76.q_rx[i]))
+			napi_disable(&dev->mt76.napi[i]);
+	}
+	mt7915_mcu_exit(dev);
+	mt76_connac2_tx_token_put(&dev->mt76);
+	mt7915_dma_cleanup(dev);
+	tasklet_disable(&dev->mt76.irq_tasklet);
+
+	if (is_mt798x(&dev->mt76))
+		mt7986_wmac_disable(dev);
+}
+
 static int
 mt7915_init_hardware(struct mt7915_dev *dev, struct mt7915_phy *phy2)
 {
@@ -902,19 +919,28 @@ mt7915_init_hardware(struct mt7915_dev *dev, struct mt7915_phy *phy2)
 
 	ret = mt7915_mcu_init(dev);
 	if (ret)
-		return ret;
+		goto error;
 
 	ret = mt7915_eeprom_init(dev);
 	if (ret < 0)
-		return ret;
+		goto error;
 
 	if (dev->cal) {
 		ret = mt7915_mcu_apply_group_cal(dev);
 		if (ret)
-			return ret;
+			goto error;
 	}
 
-	return mt7915_global_wcid_init(dev);
+	ret = mt7915_global_wcid_init(dev);
+	if (ret)
+		goto error;
+
+	return 0;
+
+error:
+	mt7915_stop_hardware(dev);
+
+	return ret;
 }
 
 void mt7915_set_stream_vht_txbf_caps(struct mt7915_phy *phy)
@@ -1256,23 +1282,6 @@ static void mt7915_unregister_ext_phy(struct mt7915_dev *dev)
 	ieee80211_free_hw(mphy->hw);
 }
 
-static void mt7915_stop_hardware(struct mt7915_dev *dev)
-{
-	int i;
-
-	mt76_for_each_q_rx(&dev->mt76, i) {
-		if (!mt76_queue_is_wed_rro(&dev->mt76.q_rx[i]))
-			napi_disable(&dev->mt76.napi[i]);
-	}
-	mt7915_mcu_exit(dev);
-	mt76_connac2_tx_token_put(&dev->mt76);
-	mt7915_dma_cleanup(dev);
-	tasklet_disable(&dev->mt76.irq_tasklet);
-
-	if (is_mt798x(&dev->mt76))
-		mt7986_wmac_disable(dev);
-}
-
 static void mt7915_set_hw_init_done(struct mt7915_dev *dev, bool done)
 {
 	spin_lock_bh(&dev->mt76.lock);

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261230-mt7915-failed-init-c0c966d0fbec

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

