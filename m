From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 04:37:14 -0500
Subject: [PATCH mt76 2/3] wifi: mt76: mt792x: mark the bus hung after
 -EPROTO on a vendor request
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-1d164c1d-v1-2-3e4a4e9c9e3a@proton.me>
References: <20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me>
In-Reply-To: <20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me>
To: Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-kernel@vger.kernel.org, Sean Wang <sean.wang@mediatek.com>, 
 WangYuli <wangyuli@uniontech.com>, linux-usb@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 linux-mediatek@lists.infradead.org, Shayne Chen <shayne.chen@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, linux-wireless@vger.kernel.org, 
 Xu Rao <raoxu@uniontech.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797586632; l=9631;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=o/CQYdcNkUVZlx1OqNB9MRUFkm7RvNas1LGY1xxBEzI=;
 b=8lDA06OsY5jWxM0fVOGBLrUZGkCOp/oHQbeYW8hySBFFCUNRflqBgEog969gYbJkdffHi8twY
 adbB+HYt6dUBwJJsHoSXy/8L3hOzsUbimWyCWz15oc5ZyZiqBtPMKlF
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit f1b1e133a770 ("wifi: mt76: mt76u_vendor_request: Do not
print error messages when -EPROTO"), __mt76u_vendor_request() handles
-EPROTO as -ENODEV and marks the device removed: an unplug can end a
control transfer with -EPROTO, and the retries used to fill the log.
But a transfer can also fail with -EPROTO on a device that stays
attached. Then every register access is dropped, a chip reset does
nothing and nothing resets the USB device, until the driver is bound
again.

For mt792x-usb, handle -EPROTO as a hung bus, the same way as a request
that times out: stop register access and queue a USB reset. The request
is not tried again, so an unplug still does not fill the log. mt76x0u,
mt76x2u and mt7663u keep marking the device removed on -EPROTO.

Fixes: f1b1e133a770 ("wifi: mt76: mt76u_vendor_request: Do not print error messages when -EPROTO")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is the mt76 tree at
5b05cc15b1f4; "after" is that tree with the series and the two fixes
it needs. One vendor request fails with -EPROTO after 15 s of work,
and the MT7921U model stays attached:

  before:  "device marked removed". No USB reset. No vendor request
           reaches the model again, and a chip reset through debugfs
           does nothing. A scan started 5 s after the error had not
           returned after 120 s (-)
  after:   "marking bus hung", and the port is reset 0.2 s later. The
           driver probes again, a new interface is there 0.7 s after
           the error, and 200 frames pass on it

A test build of "after" that does not turn the new handling on for
mt792x gives the "before" result (-).

The same on the MT7925U model: before, "device marked removed" and no
reset (-); after, the port is reset 0.2 s after the error, a new
interface is there 0.9 s after it, and a scan on it ends.

With 1/3, the reset waits if the device was bound less than 10 s ago,
and the resets stop if the error comes back:

  error 0.5 s after the bind:  the reset comes 10.2 s after the bind.
                               No vendor request reaches the model
                               in between (-)
  error about 15.6 s after     the first two resets come at once, the
  each bind (MT7925U model):   third 60.7 s after its bind, then 1/3's
                               line at the fourth error, once

An error inside the init work of mt7925u. The unpatched tree continues
the init after a bus hang, which is the fault that the init fix named
in the cover letter repairs. With this patch and without that fix, an
-EPROTO on a vendor request during the init reaches that fault: no
"hardware init failed", the WARNING in wiphy_register() and "register
device failed", then the reset 10.2 s after the bind. With both:
"hardware init failed", nothing is registered while the bus is hung,
the reset comes 10.1 s after the bind, and the next probe comes up.

At an unplug:

  no error before it:          the disconnect returns in 0.08 s (-)
  -EPROTO 29 ms before it,     one "marking bus hung" line. The
  while the reset waits:       disconnect returns in 0.08 s and
                               cancels the reset. No probe (-)
  -EPROTO 0.6 ms and 150 ms    the reset was queued or running. The
  before it, with the reset    USB core's "USB disconnect" line came
  not waiting:                 6 ms and 0.70 s after the unplug. No
                               reset later, and the next plug works

So an unplug that ends a vendor request with -EPROTO prints up to two
lines (this patch's dev_info() line and "queueing device reset"),
while the unpatched tree prints one. If the device had already used
its three resets, the second line is 1/3's give-up line.

Other paths that can get the error:

  a chip reset's bus check:    one USB reset and one probe, not two
                               (-)
  the first request in a       the resume callback returns -5 and
  resume (pm_test "devices"):  mac80211 prints its two WARNINGs for
                               hardware that does not come back
                               (ieee80211_reconfig() and drv_stop()).
                               The reset runs once when tasks are
                               thawed, and a new interface is there.
                               On the mt76 tree at b46b0a6506b6
                               without the patch: "device marked
                               removed", the resume returns 0, no
                               reset, and no WARNING: mac80211 goes
                               on with a device that has no register
                               access (-)
  a request in the probe:      the probe fails with -5, as on that
                               tree without the patch. It prints
                               "queueing device reset", but its error
                               path cancels the reset. The next plug
                               works (-)

No kernel report in these runs except the WARNINGs named above; no
lockdep report in the runs on the models not marked (-).

On real hardware the error has only been injected. One MT7921AU,
associated to an AP, through QEMU USB passthrough: a kretprobe on
usb_control_msg() replaced the return value of one vendor request with
-EPROTO; the request itself ran. These runs were on the mt76 tree at
b46b0a6506b6, with an earlier version of this patch, without 1/3 and
without lockdep:

  before:  the link stays up and traffic passes, but every register
           reads 0xffffffff, a chip reset through debugfs does
           nothing, and "iw scan" did not return in 198 s
  after:   in the first run (btusb not loaded) the new interface was
           associated again 6.6 s after the error. In the second:
           port reset 1.5 s after the error, new interface at 3.3 s,
           associated again at 14.2 s; btusb, on the same USB device,
           set Bluetooth up again in 138 ms

These runs show that the reset path works on an adapter in working
order. They do not show what a real -EPROTO looks like, nor that a
reset is what it needs. On that adapter, the patch costs the link, for
about 7 s in the first run and 14 s in the second, and, in the second,
a new Bluetooth setup. Before, the link stayed up with a chip that
could no longer be reset or scanned. With 1/3, the reset for an error
in the first 10 s after a bind waits until 10 s.

Why only -EPROTO: it is the error that the driver turns into
"removed" today. -EILSEQ and -ETIME, which host controllers can report
for the same faults, are retried, and a request that still fails after
its retries is handled as one that timed out: the bus is marked hung
and the device is reset.
---
 drivers/net/wireless/mediatek/mt76/mt76.h       |  1 +
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c |  6 +++++-
 drivers/net/wireless/mediatek/mt76/usb.c        | 13 +++++++++++++
 3 files changed, 19 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt76.h b/drivers/net/wireless/mediatek/mt76/mt76.h
index 215e8456219b..fecbd240032b 100644
--- a/drivers/net/wireless/mediatek/mt76/mt76.h
+++ b/drivers/net/wireless/mediatek/mt76/mt76.h
@@ -723,6 +723,7 @@ struct mt76_usb {
 	u8 out_ep[__MT_EP_OUT_MAX];
 	u8 in_ep[__MT_EP_IN_MAX];
 	void (*ctrl_timeout)(struct mt76_dev *dev, int err);
+	bool ctrl_eproto;
 	bool sg_en;
 
 	struct mt76u_mcu {
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index e30caa3f7773..7997cd4655ee 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -291,6 +291,7 @@ void mt792xu_reset_work_init(struct mt792x_dev *dev)
 		mt792xu_reset_rec_get(interface_to_usbdev(usb_intf));
 	atomic_set(&dev->usb_reset_pending, 0);
 	dev->mt76.usb.ctrl_timeout = mt792xu_ctrl_timeout;
+	dev->mt76.usb.ctrl_eproto = true;
 }
 EXPORT_SYMBOL_GPL(mt792xu_reset_work_init);
 
@@ -544,7 +545,10 @@ static void mt792xu_wait_udma_idle(struct mt792x_dev *dev)
 
 	mt76_set(dev, MT_UDMA_WLCFG_0, MT_WL_RX_FLUSH);
 
-	/* after mt76_set() above, a device that is gone is marked removed */
+	/* After mt76_set() above, a device that is gone is marked removed.
+	 * One that got -EPROTO has its bus marked hung: the poll below then
+	 * reads 0 and returns at once.
+	 */
 	if (test_bit(MT76_REMOVED, &dev->mphy.state))
 		return;
 
diff --git a/drivers/net/wireless/mediatek/mt76/usb.c b/drivers/net/wireless/mediatek/mt76/usb.c
index 6e0c783f59c4..402fb28b43cc 100644
--- a/drivers/net/wireless/mediatek/mt76/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/usb.c
@@ -36,6 +36,19 @@ int __mt76u_vendor_request(struct mt76_dev *dev, u8 req, u8 req_type,
 
 		ret = usb_control_msg(udev, pipe, req, req_type, val,
 				      offset, buf, len, MT_VEND_REQ_TOUT_MS);
+		if (ret == -EPROTO && dev->usb.ctrl_eproto &&
+		    dev->usb.ctrl_timeout) {
+			/* The device may still be attached. Stop the register
+			 * access and let the driver reset it, as after a
+			 * timeout.
+			 */
+			atomic_set(&dev->bus_hung, true);
+			dev_info(dev->dev,
+				 "vendor request req:%02x off:%04x: %d, marking bus hung\n",
+				 req, offset, ret);
+			dev->usb.ctrl_timeout(dev, ret);
+			return ret;
+		}
 		if (ret == -ENODEV || ret == -EPROTO) {
 			if (!test_and_set_bit(MT76_REMOVED, &dev->phy.state) &&
 			    ret == -EPROTO)

-- 
2.56.1

