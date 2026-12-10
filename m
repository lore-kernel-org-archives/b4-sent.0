From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 16:31:38 -0500
Subject: [PATCH wireless-next 1/2] wifi: mt76: mt792x: log rx resume and
 DMA init failures in USB chip reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-69ab6138-v1-1-a572347f8b6f@proton.me>
References: <20261210-b4-disp-69ab6138-v1-0-a572347f8b6f@proton.me>
In-Reply-To: <20261210-b4-disp-69ab6138-v1-0-a572347f8b6f@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>
Cc: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-kernel@vger.kernel.org, Matthias Brugger <matthias.bgg@gmail.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, linux-wireless@vger.kernel.org, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796938297; l=3188;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=zBneqaHaz90/RYNQXFqw6E5KjnCBDf1yCdVpf7o+gd4=;
 b=dtDIc/EuD1cbr5mzerY6r2Bh8HQjN8YI0om/AC0/mxG27PfOLJxb7AaQINvYDncLgdSnhjEwc
 YYrKwHYbISHDpZrTC8oKK7UrXsR0qxhk/ag1WQaxK/R7eZGwBLBgMzM
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt7921u_mac_reset() and mt7925u_mac_reset() return just the error code
of the step that failed. When the rx resume or the DMA init fails, no
line names the step. The reset work prints "chip reset failed", but
only if all ten attempts fail.

Print the step and the error code for those two steps.

Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    Both lines were seen on the model from the cover letter. With rx DMA
    held busy, every attempt prints "chip reset: DMA init failed: -110":
    240 lines in 89 s, ten per round of the reset work. The existing
    "Timeout for power on" line also prints once per attempt.
    When one usb_submit_urb() in the rx resume is made to fail with -ENOMEM
    (dummy_hcd module parameter), that attempt prints
    "chip reset: rx resume failed: -12". The next attempt completes. The
    kthread_park() warning from the cover letter shows up in this test,
    before and after. Before, neither test has a line that names the step.
    By inspection, some other failures in the chip reset still print
    nothing: a failed bulk send of an MCU command, and a failure in
    mt792xu_wfsys_reset(), whose result the chip reset does not check.
---
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c | 10 ++++++++--
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c | 10 ++++++++--
 2 files changed, 16 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
index 90b9bdf15e9a..8adfd4acae31 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
@@ -110,16 +110,22 @@ static int mt7921u_mac_reset(struct mt792x_dev *dev)
 
 	clear_bit(MT76_MCU_RESET, &dev->mphy.state);
 	err = mt76u_resume_rx(&dev->mt76);
-	if (err)
+	if (err) {
+		dev_err(dev->mt76.dev, "chip reset: rx resume failed: %d\n",
+			err);
 		goto out;
+	}
 
 	err = mt792xu_mcu_power_on(dev);
 	if (err)
 		goto out;
 
 	err = mt792xu_dma_init(dev, false);
-	if (err)
+	if (err) {
+		dev_err(dev->mt76.dev, "chip reset: DMA init failed: %d\n",
+			err);
 		goto out;
+	}
 
 	mt76_wr(dev, MT_SWDEF_MODE, MT_SWDEF_NORMAL_MODE);
 	mt76_set(dev, MT_UDMA_TX_QSEL, MT_FW_DL_EN);
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
index b1f6ef35fffb..05542147b2d9 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
@@ -104,16 +104,22 @@ static int mt7925u_mac_reset(struct mt792x_dev *dev)
 
 	clear_bit(MT76_MCU_RESET, &dev->mphy.state);
 	err = mt76u_resume_rx(&dev->mt76);
-	if (err)
+	if (err) {
+		dev_err(dev->mt76.dev, "chip reset: rx resume failed: %d\n",
+			err);
 		goto out;
+	}
 
 	err = mt792xu_mcu_power_on(dev);
 	if (err)
 		goto out;
 
 	err = mt792xu_dma_init(dev, false);
-	if (err)
+	if (err) {
+		dev_err(dev->mt76.dev, "chip reset: DMA init failed: %d\n",
+			err);
 		goto out;
+	}
 
 	mt76_wr(dev, MT_SWDEF_MODE, MT_SWDEF_NORMAL_MODE);
 	mt76_set(dev, MT_UDMA_TX_QSEL, MT_FW_DL_EN);

-- 
2.56.1

