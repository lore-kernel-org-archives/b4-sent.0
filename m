From: Christoph Krapp <achterin@gmail.com>
Date: Thu, 31 Dec 2026 13:39:10 +0100
Subject: [PATCH mt76] wifi: mt76: mt7915: stop the DMA before emptying the
 queues in a full reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mt7915-rx-dma-hang-v1-1-f49f03f7cd9f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7WCSYqReRbrIJBMboVEyVQqld
 zepy/d4/28gXBIL3LoNCn+TpFeuoE8d+MnlB2MKlcEoY7XpNc7LddAXLCuG2WFL0HpFqh9UpBi
 gDt+FY1qP0zvU3sL4t/KhJ/ul/bWOnDBScdlPTWUK56Pe9x9XYgszlwAAAA==
X-Change-ID: 20261231-mt7915-rx-dma-hang-6c0b0390fbfd
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: Shayne Chen <shayne.chen@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-wireless@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, Christoph Krapp <achterin@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798720750; l=2563;
 i=achterin@gmail.com; s=20261228; h=from:subject:message-id;
 bh=93mbs2pzx3eGmqin6pcmnkHIUAMGYc/uJ0qOuXJnWhY=;
 b=d7uWz3j+ALp5WmwQocfY7IjvusDasr5tFWFWelvcU4M0dllYgBCIqx0X3fjqe1oH5+MElv9cO
 NOoYKnj/zlDB7wLVm7/OsKw5hyqPGxa5ptI3UpHvlMtaP+ahcskYjVP
X-Developer-Key: i=achterin@gmail.com; a=ed25519;
 pk=9L4CrZCPWHcNu/C6ylT1u733Wn02NIbhnh/RsIJjeW4=
X-Endpoint-Received: by B4 Relay for achterin@gmail.com/20261228 with auth_id=2023
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7915_dma_reset() empties the rx queues while the DMA is still running,
and then resets the chip. If the chip receives something in between, the
rx DMA hangs. The reset does not recover it: the DMA is busy again as soon
as it is enabled, and the chip does not fetch the first firmware command.

The command times out after 5 seconds and the restart fails:

  Message 00000010 (seq 1) timeout
  Could not release semaphore
  Failed to get patch semaphore

The next attempt works, but Wi-Fi is off for about 5 seconds longer.

Stop the DMA before the queues are emptied, as mt7996 does.

Fixes: 8a55712d124f ("wifi: mt76: mt7915: enable full system reset support")
Signed-off-by: Christoph Krapp <achterin@gmail.com>
---
I used an LLM (Claude) to find the cause, write the fix and run the tests
below on my router. I reviewed the patch and the results.

Tested on a D-Link DIR-X1550 A1 (MT7621, MT7915DAN), using the mt76
driver from this tree (238127baf887) on OpenWrt's 6.18 kernel and
mac80211, with small changes to make it build there.

I triggered full resets by writing 7 to sys_recovery. This is how many of
them had the timeout:

test                                without the fix   with the fix
no clients                          10 of 20          0 of 14
phone sending about 900 packets/s   5 of 7            0 of 14

For the test without clients, both drivers also recorded the DMA state.
The rx DMA was busy before the chip reset in all 10 resets with the
timeout, and in none of the other 10.
---
 drivers/net/wireless/mediatek/mt76/mt7915/dma.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7915/dma.c b/drivers/net/wireless/mediatek/mt76/mt7915/dma.c
index aabd37366e86..b3fb863b49ed 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7915/dma.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7915/dma.c
@@ -593,6 +593,12 @@ int mt7915_dma_reset(struct mt7915_dev *dev, bool force)
 	struct mtk_wed_device *wed = &dev->mt76.mmio.wed;
 	int i;
 
+	/* The rx DMA can hang if it receives something after the rx queues
+	 * are emptied, and the wfsys reset does not recover it.
+	 */
+	if (force)
+		mt7915_dma_disable(dev, false);
+
 	/* clean up hw queues */
 	for (i = 0; i < ARRAY_SIZE(dev->mt76.phy.q_tx); i++) {
 		mt76_queue_tx_cleanup(dev, dev->mphy.q_tx[i], true);

---
base-commit: 238127baf88779c7d6c4656baca0882affd8276d
change-id: 20261231-mt7915-rx-dma-hang-6c0b0390fbfd

Best regards,
--  
Christoph Krapp <achterin@gmail.com>

