From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Thu, 10 Dec 2026 03:44:24 -0500
Subject: [PATCH wireless-next 5/5] wifi: mt76: mt792x: do not wait for UDMA
 idle on a device that is gone
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-disp-8f62f040-v1-5-787a36f1a1dc@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796892259; l=2922;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=oVEcJvXoocDE6n/9sojPsbYZ6pTYkouZGY+UnKnnreE=;
 b=xcjnXiHwSuVHaHYrTaulMwEGEpFvfTmJ9usRm1PMZbC8S6wkaWbHKX6j4XYTr3QjPN4kFDpzD
 XcGhNrgU008CVVuQLLJKBgtEzrEKLSd/MiNWFcZRWIM9ua7DOsUGzKg
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792xu_wait_udma_idle() sets the flush bit and then polls the busy
bits. Once the USB core has disconnected the adapter, the first vendor
request fails with -ENODEV and marks the device removed. Every read in
the poll then returns ~0, and the poll runs to its timeout. So
unplugging a running adapter blocks mt792xu_disconnect() for 1 to 2 s,
and the driver prints

  UDMA busy before WFSYS reset: WLCFG0=0xffffffff

for a device that is no longer there.

Return before the poll if the device was marked removed. mt76 sends no
vendor request to it after that.

This has to follow "wifi: mt76: mt792x: cancel the coredump work on USB
disconnect". Without that patch and without this wait, an unplug during
a coredump frees the device with the coredump work still pending.

Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Notes:
    Not a UAF fix, and after 2/5 on purpose. With this patch alone on
    wireless-next 59b2054f5e1d, tests 3 and 10 in the cover letter
    (coredump events or fw assert, then unplug) each give a KASAN UAF
    report in __run_timers() and "cannot queue mt7921_coredump_work",
    within 0.12 s of the unplug. Without the series, the same tests give no
    splat: AFAICT the coredump work's timer expires during the wait. Test 5
    (scan done events, then unplug) gives no splat with this patch alone,
    as without it. One run each, each the first test of a fresh boot. With
    1/5 to 4/5 and this patch, tests 1 to 11 give no KASAN report (test 12
    needs a test-only delay and was not run with this patch).
    A tree that has this patch without 2/5 is worse off, so there is no
    Fixes tag. The wait was added by commit a4803d1801c7 ("wifi: mt76:
    mt792x: drain USB UDMA before WFSYS reset").
    The poll is up to 101 reads with a sleep of 10 to 20 ms after each, so
    1 to 2 s. In a plain unplug of a running adapter on the model (not one
    of the 12 tests), the WFSYS reset in mt792xu_cleanup() ends 2.07 s
    after the "USB disconnect" line on wireless-next and 0.07 s after it
    with the series. The "UDMA busy" line is gone with the series. One run
    each.
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 46d04f22428a..a897d9f4807f 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -355,6 +355,10 @@ static void mt792xu_wait_udma_idle(struct mt792x_dev *dev)
 
 	mt76_set(dev, MT_UDMA_WLCFG_0, MT_WL_RX_FLUSH);
 
+	/* after mt76_set() above, a device that is gone is marked removed */
+	if (test_bit(MT76_REMOVED, &dev->mphy.state))
+		return;
+
 	if (mt76_poll_msec(dev, MT_UDMA_WLCFG_0, mask, 0,
 			   MT792X_USB_UDMA_IDLE_TIMEOUT))
 		return;

-- 
2.56.1

