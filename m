From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 15:16:10 -0500
Subject: [PATCH mt76] wifi: mt76: mt792x: queue at most one USB reset per
 binding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-32b7c47a-v1-1-2c556564de70@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqDMAwAf0XyvICJxep+ZfjQ1rhlMCeNG4L47
 +u2xzu428Ekqxicqx2yvNX0ORegUwXpFuaroI6FgWtuianD6HBUW7Dh6JPzAWNwXE8d90Q9lGz
 JMun2W17gsfoWhr+1V7xLWr83OI4PCzplZnoAAAA=
X-Change-ID: 20261218-b4-disp-32b7c47a-ba420f829119
To: Felix Fietkau <nbd@nbd.name>, Ryder Lee <ryder.lee@mediatek.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>
Cc: linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, 
 Shayne Chen <shayne.chen@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 linux-mediatek@lists.infradead.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797624969; l=6582;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=0sy7K27S9dRfRdm8mHen43mkwL3QWB87O8+0ToleyVo=;
 b=+L73ixKcEeeLTMAkCHYdkgtdIbFdVNzMyQWGUkCTW8c34SDkIX68zqJTfJmxnbpq+sLHkrjfe
 fK1debFL7Z1Bb2mmkdc4to7KWtZHLSOSWta7zk4SqxATwVlNiazygDF
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792xu_reset_work() sets usb_reset_pending back to 0 after it queues
the USB reset, so a later mt792xu_queue_usb_reset() in the same binding
queues the work again. The chip reset's bus check makes two such calls
when its vendor request times out. If the work runs again while the USB
core is resetting the device, it queues that reset once more. Unbinding
does not cancel that reset. The device is reset a second time right
after its new probe, and so is the Bluetooth function of a combo device.

Leave the flag set until the next probe, and in the teardown, set it
before the work is disabled. Both callers of mt792xu_queue_usb_reset()
mark the bus hung first, and every later register access and MCU
command of the binding then returns at once. With or without this
patch, a reset that the USB core drops leaves the binding hung until
an unbind or a replug.

Fixes: d23353688dd0 ("wifi: mt76: mt792x: add common USB transport reset helpers")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup: a software model of the MT7921U (raw_gadget on dummy_hcd),
under KASAN and lockdep. The mt76 directory is from the mt76 tree
(github.com/nbd168/wireless, branch mt76) at 5b05cc15b1f4. It is built
as modules, with and without this patch, for a 7.4-rc5 kernel from
wireless-next at cf8d283d5db6.

By reading, the window on the unpatched tree is narrow: the work has
to run between the bus check's two calls, which are a few instructions
and one dev_warn() apart. So the runs use two lab delays, the same in
both trees. One is 1.5 s in mt792xu_reset_on_bus_error(), between the
failed bus check and its own call; it widens that window. The other is
2 s at the start of mt7921u_disconnect(), so that the second run of
the work comes before the unbind disables it. The 2 s delay stands in
for btusb's disconnect on a combo device. The driver stays bound to
the model for 15 s. Then the model stops answering the next chip-id
read, all ten tries of it. A chip reset is started through debugfs at
once. That read is the chip reset's bus check. The run goes on
for 60 s after the chip reset is started, about 57 s after the bus
check's vendor request times out.

  unpatched, with the delays:
    the work runs again while the first reset is in progress: two
    queued resets, two device resets, two probes. The second reset
    starts as the probe that the first reset caused returns, 0.03 s
    after that probe began; no kernel report

  with this patch, with the delays:
    one queued reset, one device reset, one probe, and no reset in the
    50 s after that probe; no kernel report

  control, the model answers every request, both trees with the
  delays:
    the bus check passes, no reset is queued, the chip reset ends the
    same way in both trees; no kernel report

  unpatched, without the delays:
    one queued reset, one device reset, one probe (the window was not
    hit in this run); no kernel report

The same run, with the same delays, on top of v1 of the
mt792x-usb -EPROTO series as posted [1], without this patch: two
resets, as above. No kernel report.

The USB core skips a queued reset while the interface is unbinding or
unbound. The second reset is not skipped: it runs after the first
reset, once the driver is bound again.

How the USB core drops the reset (by reading, not run):
__usb_queue_reset_device() skips the reset when
usb_lock_device_for_reset() fails: -EBUSY after 1 s without the
device lock, -EHOSTUNREACH for a suspended device, -EINTR for an
interface that is being unbound. A system sleep that starts right
after the work ran is one way for that to happen: the work is on a
freezable workqueue, and the USB core's reset work is not. Nothing asks
for the reset again, with or without this patch, because every register
access and MCU command of the binding stops at the hung bus first.

In the mt76 tree, commit bc015c3f6723 ("wifi: mt76: mt792x: disable
the USB reset work before the device is freed") already stops a request
that fails after mt792xu_reset_work_cleanup() from queueing the work.
This patch is on top of that commit. In the teardown, this patch sets
the flag before the work is disabled, instead of clearing it after, so
nothing clears the flag for the rest of the binding.

The Fixes tag names the commit that added the clear in
mt792xu_reset_work(). At that commit, nothing queued the work. The
bus check's two calls came with e137e5fd245c ("wifi: mt76: mt792x: stop
USB register access after bus hang"), which made a vendor request that
times out queue the reset.

Not tested: a real adapter, mt7925u (the code is common to both), a
32-bit kernel, and a second interface of the device (the 2 s delay
stands in for btusb's disconnect).

[1] https://lore.kernel.org/all/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me/
---
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 32ab9139527d..024d0989caa8 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -28,10 +28,14 @@ static void mt792xu_reset_work(struct work_struct *work)
 		container_of(work, struct mt792x_dev, usb_reset_work);
 	struct usb_interface *usb_intf = to_usb_interface(dev->mt76.dev);
 
+	/* usb_reset_pending stays set: the device is reset at most once for
+	 * each binding. The USB core does not cancel the interface's reset
+	 * when the driver is unbound, so a second request could reset the
+	 * device that is probed next. The next probe starts with the flag
+	 * clear.
+	 */
 	if (usb_intf && usb_get_intfdata(usb_intf) == dev)
 		usb_queue_reset_device(usb_intf);
-
-	atomic_set(&dev->usb_reset_pending, 0);
 }
 
 static void mt792xu_queue_usb_reset(struct mt792x_dev *dev, int err)
@@ -115,8 +119,8 @@ void mt792xu_reset_work_cleanup(struct mt792x_dev *dev)
 	/* Every caller is tearing the device down. A control request that
 	 * fails from here on must not queue the work again.
 	 */
+	atomic_set(&dev->usb_reset_pending, 1);
 	disable_work_sync(&dev->usb_reset_work);
-	atomic_set(&dev->usb_reset_pending, 0);
 }
 EXPORT_SYMBOL_GPL(mt792xu_reset_work_cleanup);
 

---
base-commit: 5b05cc15b1f4ca4dd7f0da47e94cc44f897455a5
change-id: 20261218-b4-disp-32b7c47a-ba420f829119

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

