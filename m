From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Mon, 14 Dec 2026 20:11:13 -0500
Subject: [PATCH mt76 2/2] wifi: mt76: check the WED state only for MMIO
 devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-disp-a0e973f2-v1-2-066a18287ea7@proton.me>
References: <20261214-b4-disp-a0e973f2-v1-0-066a18287ea7@proton.me>
In-Reply-To: <20261214-b4-disp-a0e973f2-v1-0-066a18287ea7@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Ryder Lee <ryder.lee@mediatek.com>
Cc: linux-mediatek@lists.infradead.org, 
 Peter Chiu <chui-hao.chiu@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Sujuan Chen <sujuan.chen@mediatek.com>, linux-wireless@vger.kernel.org, 
 Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297071; l=7234;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=v0wMXLc//ktIJai6ZDZ7CfmGSneN2xb6h3Gk4IxY/l0=;
 b=5sRI5HdPN32ClD+K26LNfTONmGa/Qv1xUqBzlcrkYCukmkejBk43+QnV9TJ9It/pfCBDeBwmB
 BbSjxKPrZt7ATcfBlobHPzylBreT7gGxbebb/8gGAbJwrObaMvXL1kS
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct mt76_dev keeps the MMIO, USB and SDIO state in one union.
mt76_rx_poll_complete() and mt76_tx_status_skb_add() run for every bus,
and they check mtk_wed_device_active(&dev->mmio.wed). With
CONFIG_NET_MEDIATEK_SOC_WED, that check reads wed.ops, which on a USB or
SDIO device is a field of struct mt76_usb or struct mt76_sdio. On USB it
is part of usb_ctrl_mtx: a pointer that was never NULL before commit
25500ba7e77c ("locking/mutex: Remove the list_head from struct mutex").
Since that commit, it is not NULL while a task waits for the mutex.
While it is not NULL, RX frames can skip mt76_rx_aggr_reorder(), and
mt76_tx_status_skb_add() returns MT_PACKET_ID_WED for data frames that
expect an ACK and do not ask for a TX status.

Check mt76_is_mmio() first, as commit 5683e1488aa9 ("wifi: mt76: connac:
do not check WED status for non-mmio devices") did for another WED
check. Do the same in mt76_connac2_mac_fill_txs(): a USB or SDIO device
does not reach its WED branch today, so that part changes nothing.

Fixes: 4f831d18d12d ("wifi: mt76: mt7915: enable WED RX support")
Fixes: f39d499345dd ("wifi: mt76: mt7915: rework tx bytes counting when WED is active")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Which field the check reads, from two builds with the symbol defined
(x86_64, no lock debugging):

  USB, v7.0:  wed.ops is usb_ctrl_mtx.wait_list.next, which points to
              the list head, or to the first waiter while a task
              waits, so it is never NULL
  USB, mt76 tree (b46b0a6506b6):
              wed.ops is usb_ctrl_mtx.first_waiter, which is set while
              a task waits for the control request mutex
  SDIO:       wed.ops is txrx_worker.state, which is not zero while
              the txrx worker is scheduled or running (the layout is
              from the mt76 tree build; no SDIO device was run)

In the mt76 tree, the RX check also calls mtk_wed_get_rx_capa(), which
reads one more byte of the bus struct (a byte of status_worker.fn on
USB, 0xff in this build), so that call returned true here.

Tested on a software model of the MT7921U (raw_gadget on dummy_hcd)
under KASAN. Only the mt76 directory is built with the WED symbol
defined; the rest of the kernel has no WED. Test-only counters in
mt76_rx_poll_complete() count the frames on each branch. 2000 frames in
each case; the tables show how many skip mt76_rx_aggr_reorder().

v7.0 plus commit 7981aca2bd28 (6.18.y has that commit and the same
struct mutex), with this patch backported to it. No task waits for the
mutex and nothing in the test touches it:

                                      before   after
  built with the WED symbol           2000     0
  built without the WED symbol        0        not run

The mt76 tree, where a test-only hook makes one kthread hold
usb_ctrl_mtx for 3 s while a second one waits for it:

                                      before   after
  while a task waits for the mutex    2000     0
  no task waits                       0        0
  1 s after a 0.5 s wait ended        0        not run
  built without the WED symbol        0        not run

In the two rows that go from 2000 to 0, wed.ops still read non-zero
for all 2000 frames after the patch.

On mt7921u with the mt76 tree, I could make a task wait for that mutex
only with the hook. In steady state, the driver's register access runs
under the device mutex, including the debugfs regval file, so two
readers queue there and not on usb_ctrl_mtx. With one or two processes
reading a register through debugfs in a loop (about 1000 reads while
the 2000 frames arrived), no frame skipped the reorder, before or
after. By reading, a task can wait for usb_ctrl_mtx more often on
mt76x0u and mt76x2u, where the TX status work and the pre-TBTT work
read registers without the device mutex, and on mt7663u through its
ext_mac_addr debugfs file.

OpenWrt's filogic and mt7622 targets build 6.18 with
CONFIG_NET_MEDIATEK_SOC_WED=y, and its mt76 package has the USB and
SDIO drivers. I did not run anything on OpenWrt.

Not tested: what a skipped reorder does to a Block Ack session (the
model has no station); the two TX checks; SDIO; v6.2 to v6.19 (v6.6 and
v6.12 have the same struct mutex and the same start of struct mt76_usb
as v7.0, by reading); realtime and 32-bit builds, where struct mutex is
laid out differently; a whole kernel built with the WED symbol; a real
adapter.

By reading, a frame fails the PN check in mt76_check_ccmp_pn() or goes
up out of order if it arrives after a later frame of its TID and is
not reordered. Also by reading, mt7921u, mt7925u and mt7663u treat
MT_PACKET_ID_WED like MT_PACKET_ID_NO_SKB; on mt76x0u and mt76x2u,
which do not put the rate in MT_PACKET_ID_WED, the TX status of such
a frame is dropped.
---
 drivers/net/wireless/mediatek/mt76/mac80211.c        | 3 ++-
 drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c | 2 +-
 drivers/net/wireless/mediatek/mt76/tx.c              | 3 ++-
 3 files changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mac80211.c b/drivers/net/wireless/mediatek/mt76/mac80211.c
index 33eb003eccc9..c7c36505531a 100644
--- a/drivers/net/wireless/mediatek/mt76/mac80211.c
+++ b/drivers/net/wireless/mediatek/mt76/mac80211.c
@@ -1847,7 +1847,8 @@ void mt76_rx_poll_complete(struct mt76_dev *dev, enum mt76_rxq_id q,
 
 	while ((skb = __skb_dequeue(&dev->rx_skb[q])) != NULL) {
 		mt76_check_sta(dev, skb);
-		if ((mtk_wed_device_active(&dev->mmio.wed) &&
+		if ((mt76_is_mmio(dev) &&
+		     mtk_wed_device_active(&dev->mmio.wed) &&
 		     mtk_wed_get_rx_capa(&dev->mmio.wed)) ||
 		    mt76_npu_device_active(dev))
 			__skb_queue_tail(&frames, skb);
diff --git a/drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c b/drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c
index 653d5162358e..5fa262b6af96 100644
--- a/drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c
+++ b/drivers/net/wireless/mediatek/mt76/mt76_connac_mac.c
@@ -639,7 +639,7 @@ bool mt76_connac2_mac_fill_txs(struct mt76_dev *dev, struct mt76_wcid *wcid,
 	txs = le32_to_cpu(txs_data[0]);
 
 	/* PPDU based reporting */
-	if (mtk_wed_device_active(&dev->mmio.wed) &&
+	if (mt76_is_mmio(dev) && mtk_wed_device_active(&dev->mmio.wed) &&
 	    FIELD_GET(MT_TXS0_TXS_FORMAT, txs) > 1) {
 		stats->tx_bytes +=
 			le32_get_bits(txs_data[5], MT_TXS5_MPDU_TX_BYTE) -
diff --git a/drivers/net/wireless/mediatek/mt76/tx.c b/drivers/net/wireless/mediatek/mt76/tx.c
index 04a4de04d573..55103e791fa4 100644
--- a/drivers/net/wireless/mediatek/mt76/tx.c
+++ b/drivers/net/wireless/mediatek/mt76/tx.c
@@ -139,7 +139,8 @@ mt76_tx_status_skb_add(struct mt76_dev *dev, struct mt76_wcid *wcid,
 
 	if (!(info->flags & (IEEE80211_TX_CTL_REQ_TX_STATUS |
 			     IEEE80211_TX_CTL_RATE_CTRL_PROBE))) {
-		if (mtk_wed_device_active(&dev->mmio.wed) &&
+		if (mt76_is_mmio(dev) &&
+		    mtk_wed_device_active(&dev->mmio.wed) &&
 		    ((info->flags & IEEE80211_TX_CTL_HW_80211_ENCAP) ||
 		     ieee80211_is_data(hdr->frame_control)))
 			return MT_PACKET_ID_WED;

-- 
2.56.1

