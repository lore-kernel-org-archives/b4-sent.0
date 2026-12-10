From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 03:44:23 -0500
Subject: [PATCH wireless-next 4/5] wifi: mt76: mt792x: disable the USB
 reset work before the device is freed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-8f62f040-v1-4-787a36f1a1dc@proton.me>
References: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
In-Reply-To: <20261210-b4-disp-8f62f040-v1-0-787a36f1a1dc@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: Hao Zhang <hao.zhang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Rong Yan <rong.yan@mediatek.com>, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sean Wang <sean.wang@mediatek.com>, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, Leon Yen <leon.yen@mediatek.com>, 
 linux-kernel@vger.kernel.org, Nelson Yu <nelson.yu@mediatek.com>, 
 Mingyen Hsieh <mingyen.hsieh@mediatek.com>, linux-wireless@vger.kernel.org, 
 Deren Wu <deren.wu@mediatek.com>, 
 Devin Wittmayer <lucid_duck@justthetip.ca>, 
 Quan Zhou <quan.zhou@mediatek.com>, Viktor Pashaiev <w.paszajew@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796892259; l=3288;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=7kXZsYXSN/xw/NQoQpfgF/4fsCXjz+gmLWJfAYwbu5g=;
 b=rKh3WkRy6TPMEMvccfeENvQO6xnIT/QyeOKiP8B2Ck2mTYSVScqrPTVSFXYTsUGsCdkvAJVs7
 /EVOjESDR7IAAVBzm2bOGh3A6Dyc2XfUqgpUkoSthu6Ser0N8iIGoTU
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792xu_reset_work_cleanup() cancels usb_reset_work, but a control
request that fails later queues it again through the ctrl_timeout hook.
mt792xu_disconnect() still sends control requests after that call: in
mt76_unregister_device() and in the WFSYS reset that mt792xu_cleanup()
runs. If the work has not run by the time mt76_free_device() returns,
it runs on a freed device.

Disable the work instead of canceling it. No caller needs a USB reset
after mt792xu_reset_work_cleanup() runs: the two probe error paths and
mt792xu_disconnect() are tearing the device down. Print the "queueing
device reset" line only when the work was queued.

The work normally runs at once. The use-after-free was seen only with
a delay added to the work.

Fixes: e137e5fd245c ("wifi: mt76: mt792x: stop USB register access after bus hang")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    Test 12 in the cover letter. The test delays the work with a 3 s
    msleep() (test only) before mt792xu_reset_work() first reads the device
    structure. Right before an unbind, the model stops answering the UHW
    requests (mt792xu_uhw_rr(), mt792xu_uhw_wr()). The WFSYS reset in the
    teardown sends the first such request. On wireless-next this gives
    "BUG: KASAN: use-after-free in mt792xu_reset_work+0xdd/0xf0". With 1/5
    to 4/5 and the same delay, the work does not run (kprobe on the work:
    0 hits, 1 without the series), there is no splat, and the log has
    "marking bus hung" without the "queueing device reset" line. One run
    each.
    A chip reset that is still running can also queue the work, from
    mt792xu_reset_on_bus_error(). 1/5 waits for that reset before
    mt792xu_reset_work_cleanup() runs. 1/5 also rejects later resets, so
    that path does not need this patch.
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 12 +++++++-----
 1 file changed, 7 insertions(+), 5 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index d1979c461d43..46d04f22428a 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -36,13 +36,12 @@ static void mt792xu_reset_work(struct work_struct *work)
 
 static void mt792xu_queue_usb_reset(struct mt792x_dev *dev, int err)
 {
-	if (!atomic_xchg(&dev->usb_reset_pending, 1)) {
+	/* schedule_work() fails once the teardown has disabled the work */
+	if (!atomic_xchg(&dev->usb_reset_pending, 1) &&
+	    schedule_work(&dev->usb_reset_work))
 		dev_warn(dev->mt76.dev,
 			 "USB transport access failed (%d), queueing device reset\n",
 			 err);
-
-		schedule_work(&dev->usb_reset_work);
-	}
 }
 
 static u32 mt792xu_bus_hung_rr(struct mt76_dev *mdev, u32 offset)
@@ -108,7 +107,10 @@ EXPORT_SYMBOL_GPL(mt792xu_reset_work_init);
 
 void mt792xu_reset_work_cleanup(struct mt792x_dev *dev)
 {
-	cancel_work_sync(&dev->usb_reset_work);
+	/* Every caller is tearing the device down. A control request that
+	 * fails from here on must not queue the work again.
+	 */
+	disable_work_sync(&dev->usb_reset_work);
 	atomic_set(&dev->usb_reset_pending, 0);
 }
 EXPORT_SYMBOL_GPL(mt792xu_reset_work_cleanup);

-- 
2.56.1

