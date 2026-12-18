From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 04:37:13 -0500
Subject: [PATCH mt76 1/3] wifi: mt76: mt792x: limit the USB resets of a
 device that keeps failing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-1d164c1d-v1-1-3e4a4e9c9e3a@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797586632; l=20455;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=XgCSrFRd3OebnrPkQVe98Wdzk6/eMtvDUYWMrOy7CXA=;
 b=A3cNMGt1yFOXjX9DbRu66jsTzE51HM3L+JLQIm8aGd9G7W9lASiIFVxoj3oA1+HTeoZq+YlcR
 BbxUysclS+FCAqcMCjrmRR0wIcJfaCNY5oRWDUCthznrQEHv4UcUvdC
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792x-usb resets the USB device when its control path stops answering.
The reset unbinds the driver and probes the device again. If the failure
comes back after each probe, the device is reset each time, with no
limit. Each reset also resets the Bluetooth function of a combo device.

Count the resets in a record that outlives the unbind, keyed by the
name of the USB device. Before the first and the second reset, wait
until the device has been bound for 10 s; before the third, for 60 s.
After three resets, the next error makes the driver give up: it
prints one line, closes the interfaces and does not reset the device
again. The count starts from zero when an error comes 10 minutes or
more after the last reset, when the USB core removes the device, and
when mt792x-usb is loaded again.

Fixes: 161596f033e8 ("wifi: mt76: mt7921u: escalate broken USB transport to device reset")
Fixes: e137e5fd245c ("wifi: mt76: mt792x: stop USB register access after bus hang")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is the mt76 tree at
5b05cc15b1f4; "after" is that tree with the series and the two fixes
it needs. The MT7921U model stops answering vendor requests at the
same register read after every SET_CONFIGURATION, so every binding
ends in a control timeout and a USB reset:

  before:  58 resets in 240 s, and they keep coming (-)
  after:   3 resets, 18.4 s, 10.0 s and 61.6 s after each bind, then
           "USB transport access failed (-110) after 3 device resets,
           giving up; replug the device to try again", once. No reset
           in the 180 s after that line. (The first reset is at 18.4 s
           because the model is told to stop 15 s into the first
           binding)

With -EPROTO on the command endpoint after every probe (3/3): resets
10.2 s, 10.4 s and 61.1 s after each bind, then the line above with
-71, once. In both runs the interface is registered but down at the
error that makes the driver give up, so there is nothing to close. The
third wait is longer than 60 s because a timer that long is rounded up
by the timer wheel (by up to about 4 s at HZ=1000).

The give-up with an interface up (four errors, one in each binding,
the last with the interface up):

  the interface:   down 16 ms after the give-up line, and it stays
                   registered. "ip link set up" gives "Input/output
                   error". A scan gives "Network is down"
  a scan in        returns ("scan aborted!") 16 ms after the give-up
  flight:          line. Without the close (a test build) it had not
                   returned after 30 s and a second scan got
                   -EBUSY (-)
  a system sleep   (pm_test "devices") no kernel report, twice.
  after it:        Without the close the first resume prints
                   mac80211's two WARNINGs for hardware that does not
                   come back (ieee80211_reconfig() and drv_stop()),
                   and mac80211 closes the interface at that point (-)
  unplug at once,  the disconnect returns in 0.09 s and 0.06 s; the
  and 20 ms after  next plug works (200 frames)
  the line:
  rmmod right      rmmod of mt7921u and of mt792x-usb return in
  after the line:  0.17 s and 0.11 s
  a scheduled      no kernel report. Without the scheduled-scan fix
  scan running:    named in the cover letter, the close gives the
                   WARNINGs in cfg80211_netdev_notifier_call() and
                   ieee80211_request_sched_scan_stop() (-)

In these runs the driver did not give up on a device that the reset
heals. One error after 15 s of work: the reset comes at once and 200
frames pass on the new interface. One error in each of the first two
bindings: two resets, then 540 s of work with no reset.

What clears the count:

  unplug and plug:          yes. After the give-up, an unplug and a
                            plug: three resets again (10.1 s, 10.4 s
                            and 62.6 s after each bind), then the line
  unplug with no driver     yes. After the give-up, the interface
  bound, or inside a        unbound in sysfs, then an unplug and a
  reset:                    plug: the reset for the next error comes
                            10.2 s after the bind. Unplugged 0.2 s
                            after the third reset began: the same,
                            10.2 s
  the host controller       yes. The device goes away and comes back
  bound again:              with the same name and address: three
                            resets again, then the line
  600 s with no reset:      yes. With two resets counted, the reset
                            for an error 660 s after the second one
                            comes at once, and the next one waits
                            10 s, as after one reset. In another run
                            the error comes 540 s after the second
                            reset: it gets the third reset, and the
                            next error gives the line
  mt792x-usb loaded again:  yes. After the give-up, both modules are
                            removed and loaded again: the reset for
                            the next error comes 10.4 s after the bind
  unbind and bind in sysfs: no. After the give-up, the next error
                            gives the line again. With three resets
                            counted and 610 s of work before the
                            unbind and bind, the reset for the next
                            error comes at once

The 600 s is counted from the last reset, and time asleep counts.

While a reset waits, the bus stays marked hung, for up to about a
minute:

  unplug:         the disconnect returns in 0.08 s; no reset and no
                  probe follow (-)
  rmmod mt7921u:  returns in 0.11 s (-)
  system sleep,   (pm_test "devices") the reset does not run during
  interface       the sleep; it runs once when tasks are thawed, and
  down:           the interface comes back (-)
  system sleep,   the resume prints mac80211's two WARNINGs named
  interface up:   above; then the reset runs once when tasks are
                  thawed, and a new interface is there

So two kinds of sleep still end in those WARNINGs: one that falls in a
wait with an interface up, and one whose resume is where the driver
gives up. In the second, the close runs only when tasks are thawed;
after the thaw the interface is down and "ip link set up" gives
"Input/output error". 2/3's notes have a third kind, an error in the
resume itself. By inspection, a control timeout in a resume gives
those WARNINGs on the unpatched tree.

No kernel report in these runs except the WARNINGs named above. The
runs not marked (-) had lockdep; no lockdep report.

One test build takes out the two lines that clear the record when the
USB core removes the device. With it, the driver gives up at the first
error of a device that is plugged in again after three resets: after
an unplug and a plug, after the host controller is bound again, and
after an unplug inside the third reset.

Why the count is kept outside struct mt792x_dev. The driver has no
pre_reset and post_reset callbacks, so a USB reset unbinds it and
probes the device again. A count in struct mt792x_dev is lost at the
unbind. The removal of the device is seen through the USB notifier
chain: the core unbinds the driver before a reset, so a device that
goes away when the reset fails, or while it runs, is removed with no
driver bound.

Why the driver stops, and where the numbers come from. A USB reset of
this device also resets its Bluetooth function, and btusb has no
pre_reset and post_reset callbacks; commits cf3431c67e6d and
15f8dc41b42b took the USB reset out of the probe for that reason. So
resets are not free, and a fault that three of them did not cure needs
a replug. r8152 also gives up after three resets
(REGISTER_ACCESS_MAX_RESETS), but it counts resets with no register
access that worked in between. It can do that because it has pre_reset
and post_reset and is not probed again. Here every probe has accesses
that work, so a success cannot clear the count. iwlwifi keeps its
count in a list keyed by the device's name (restart_data_list), which
is where the idea for the record comes from. It does not stop: after
its last step it waits 60 s (IWL_TRANS_RESET_DELAY) and resets again,
and it forgets the count after 7 s with no error. The 60 s here is
that wait. The 600 s is much more than its 7 s because a device that
fails 8 s after each bind would never be stopped. 10 s and 600 s are
choices, not measured needs.

What the limit costs, and where it does not hold:

  - The driver gives up on a device that each reset heals, if it fails
    four times, each less than 10 minutes after the reset before it,
    while the unpatched tree resets it each time. No run had errors
    minutes apart except the three in the "What clears the count"
    table above.
  - The first reset of a device bound for less than 10 s waits until
    10 s, while the unpatched tree resets at once.
  - A reset that ends in a new enumeration removes the USB device, and
    the count starts again: such a device is reset 10 s after each
    bind, with no limit. With the model made to be enumerated again at
    each reset: 21 resets in 240 s and no give-up line. With one error
    only, that reset heals it (a new address, 200 frames). The one
    real adapter kept its address across its resets (through QEMU).
  - After the give-up, a device that cannot be unplugged comes back
    when mt792x-usb is loaded again, after a reboot, or after anything
    that makes the hub enumerate it again.

Not tested: this patch on a real adapter. A 32-bit kernel. A station
that is associated at the give-up (the model cannot associate).
WoWLAN.
---
 drivers/net/wireless/mediatek/mt76/mt792x.h     |   5 +-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 230 ++++++++++++++++++++++--
 2 files changed, 224 insertions(+), 11 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt792x.h b/drivers/net/wireless/mediatek/mt76/mt792x.h
index 2ece85a0022b..ba1489431119 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x.h
+++ b/drivers/net/wireless/mediatek/mt76/mt792x.h
@@ -453,8 +453,11 @@ struct mt792x_dev {
 	wait_queue_head_t wait;
 
 	struct work_struct init_work;
-	struct work_struct usb_reset_work;
+	struct delayed_work usb_reset_work;
+	u64 usb_probe_jiffies;
+	struct mt792xu_reset_rec *usb_reset_rec;
 	atomic_t usb_reset_pending;
+	bool usb_reset_stop;
 
 	u8 fw_debug;
 	u8 fw_features;
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 32ab9139527d..e30caa3f7773 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
@@ -4,8 +4,16 @@
  * Author: Lorenzo Bianconi <lorenzo@kernel.org>
  */
 
+#include <linux/jiffies.h>
 #include <linux/kernel.h>
+#include <linux/list.h>
 #include <linux/module.h>
+#include <linux/mutex.h>
+#include <linux/notifier.h>
+#include <linux/rtnetlink.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+#include <linux/timekeeping.h>
 #include <linux/usb.h>
 
 #include "mt792x.h"
@@ -13,6 +21,129 @@
 
 #define MT792X_USB_TX_TIMEOUT_LIMIT	50000
 #define MT792X_USB_UDMA_IDLE_TIMEOUT	1000
+#define MT792X_USB_RESET_OK_TIME	600	/* s */
+
+/* How long the device must have been bound before the next USB reset,
+ * indexed by the number of resets counted. After the last one the driver
+ * stops resetting the device.
+ */
+static const unsigned long mt792xu_reset_wait[] = {
+	10 * HZ, 10 * HZ, 60 * HZ,
+};
+
+/* A USB reset unbinds the driver and probes the device again, so the
+ * resets are counted here, in a record keyed by the name of the USB
+ * device. The record is cleared when the USB device's own driver is
+ * unbound, as it is whenever the device is removed. Records are freed
+ * when the module is unloaded: there is one per device name.
+ */
+struct mt792xu_reset_rec {
+	struct list_head list;
+	time64_t reset_time;
+	unsigned int count;
+	bool issued;
+	char name[];
+};
+
+static LIST_HEAD(mt792xu_reset_recs);
+static DEFINE_MUTEX(mt792xu_reset_lock);
+
+static struct mt792xu_reset_rec *mt792xu_reset_rec_find(const char *name)
+{
+	struct mt792xu_reset_rec *rec;
+
+	list_for_each_entry(rec, &mt792xu_reset_recs, list) {
+		if (!strcmp(rec->name, name))
+			return rec;
+	}
+
+	return NULL;
+}
+
+static struct mt792xu_reset_rec *mt792xu_reset_rec_get(struct usb_device *udev)
+{
+	const char *name = dev_name(&udev->dev);
+	struct mt792xu_reset_rec *rec, *new;
+	size_t len = strlen(name) + 1;
+
+	/* Allocated before the lock is taken: nothing waits for memory
+	 * under it.
+	 */
+	new = kzalloc(struct_size(new, name, len), GFP_KERNEL);
+
+	mutex_lock(&mt792xu_reset_lock);
+
+	rec = mt792xu_reset_rec_find(name);
+	if (!rec && new) {
+		memcpy(new->name, name, len);
+		list_add(&new->list, &mt792xu_reset_recs);
+		rec = new;
+		new = NULL;
+	}
+
+	/* This driver has asked for a reset since the device was last removed.
+	 * A request that the USB core dropped is counted too.
+	 */
+	if (rec && rec->issued) {
+		rec->issued = false;
+		if (rec->count < ARRAY_SIZE(mt792xu_reset_wait))
+			rec->count++;
+	}
+
+	mutex_unlock(&mt792xu_reset_lock);
+
+	kfree(new);
+
+	return rec;
+}
+
+static int mt792xu_usb_notify(struct notifier_block *nb, unsigned long action,
+			      void *data)
+{
+	struct usb_device *udev = data;
+	struct mt792xu_reset_rec *rec;
+
+	if (action != USB_DEVICE_REMOVE)
+		return NOTIFY_DONE;
+
+	/* The next device bound under this name starts from zero. */
+	mutex_lock(&mt792xu_reset_lock);
+	rec = mt792xu_reset_rec_find(dev_name(&udev->dev));
+	if (rec) {
+		rec->count = 0;
+		rec->issued = false;
+	}
+	mutex_unlock(&mt792xu_reset_lock);
+
+	return NOTIFY_OK;
+}
+
+static struct notifier_block mt792xu_usb_nb = {
+	.notifier_call = mt792xu_usb_notify,
+};
+
+static unsigned int mt792xu_reset_count(struct mt792x_dev *dev)
+{
+	struct mt792xu_reset_rec *rec = dev->usb_reset_rec;
+	unsigned int count;
+
+	if (!rec)
+		return 0;
+
+	mutex_lock(&mt792xu_reset_lock);
+
+	/* The last reset helped for a long time: this is a new failure.
+	 * Time asleep counts.
+	 */
+	if (ktime_get_boottime_seconds() - rec->reset_time >=
+	    MT792X_USB_RESET_OK_TIME)
+		rec->count = 0;
+	count = rec->count;
+
+	mutex_unlock(&mt792xu_reset_lock);
+
+	return count;
+}
 
 static int mt792xu_read32(struct mt76_dev *dev, u32 addr, void *buf)
 {
@@ -25,25 +156,72 @@ static int mt792xu_read32(struct mt76_dev *dev, u32 addr, void *buf)
 static void mt792xu_reset_work(struct work_struct *work)
 {
 	struct mt792x_dev *dev =
-		container_of(work, struct mt792x_dev, usb_reset_work);
+		container_of(work, struct mt792x_dev, usb_reset_work.work);
 	struct usb_interface *usb_intf = to_usb_interface(dev->mt76.dev);
 
-	if (usb_intf && usb_get_intfdata(usb_intf) == dev)
+	/* The driver gave up, so usb_reset_pending stays set. Close the
+	 * interfaces of a device that will not be reset again. That also
+	 * ends a scan in flight.
+	 */
+	if (dev->usb_reset_stop) {
+		rtnl_lock();
+		cfg80211_shutdown_all_interfaces(mt76_hw(dev)->wiphy);
+		rtnl_unlock();
+		return;
+	}
+
+	if (usb_intf && usb_get_intfdata(usb_intf) == dev) {
+		if (dev->usb_reset_rec) {
+			mutex_lock(&mt792xu_reset_lock);
+			dev->usb_reset_rec->reset_time =
+				ktime_get_boottime_seconds();
+			dev->usb_reset_rec->issued = true;
+			mutex_unlock(&mt792xu_reset_lock);
+		}
 		usb_queue_reset_device(usb_intf);
+	}
 
 	atomic_set(&dev->usb_reset_pending, 0);
 }
 
 static void mt792xu_queue_usb_reset(struct mt792x_dev *dev, int err)
 {
+	u64 up = get_jiffies_64() - dev->usb_probe_jiffies;
+	unsigned long delay = 0;
+	unsigned int count;
+
+	if (atomic_xchg(&dev->usb_reset_pending, 1))
+		return;
+
+	/* A USB reset probes the device again. If the error comes back each
+	 * time, wait before each reset, longest before the last, and then
+	 * stop. usb_reset_pending stays set, so the line below is printed once.
+	 */
+	count = mt792xu_reset_count(dev);
+	if (count >= ARRAY_SIZE(mt792xu_reset_wait)) {
+		dev_err(dev->mt76.dev,
+			"USB transport access failed (%d) after %u device resets, giving up; replug the device to try again\n",
+			err, count);
+		/* Close the interfaces from the work: this caller may hold
+		 * the wiphy lock or the device mutex.
+		 */
+		dev->usb_reset_stop = true;
+		queue_delayed_work(system_freezable_wq, &dev->usb_reset_work,
+				   0);
+		return;
+	}
+
+	if (up < mt792xu_reset_wait[count])
+		delay = mt792xu_reset_wait[count] - up;
+
 	/* Use the freezable workqueue so that the reset does not run during
 	 * a system sleep: a suspended device is not reset, and until the
 	 * resume is over, the PM core holds the locks that the reset and its
-	 * unbind need. queue_work() fails once the teardown has disabled
-	 * the work.
+	 * unbind need. queue_delayed_work() fails once the teardown has
+	 * disabled the work.
 	 */
-	if (!atomic_xchg(&dev->usb_reset_pending, 1) &&
-	    queue_work(system_freezable_wq, &dev->usb_reset_work))
+	if (queue_delayed_work(system_freezable_wq, &dev->usb_reset_work,
+			       delay))
 		dev_warn(dev->mt76.dev,
 			 "USB transport access failed (%d), queueing device reset\n",
 			 err);
@@ -104,7 +282,13 @@ static void mt792xu_ctrl_timeout(struct mt76_dev *mdev, int err)
 
 void mt792xu_reset_work_init(struct mt792x_dev *dev)
 {
-	INIT_WORK(&dev->usb_reset_work, mt792xu_reset_work);
+	struct usb_interface *usb_intf = to_usb_interface(dev->mt76.dev);
+
+	INIT_DELAYED_WORK(&dev->usb_reset_work, mt792xu_reset_work);
+	dev->usb_probe_jiffies = get_jiffies_64();
+	/* Without the record the resets are not counted, only spaced out. */
+	dev->usb_reset_rec =
+		mt792xu_reset_rec_get(interface_to_usbdev(usb_intf));
 	atomic_set(&dev->usb_reset_pending, 0);
 	dev->mt76.usb.ctrl_timeout = mt792xu_ctrl_timeout;
 }
@@ -115,8 +299,8 @@ void mt792xu_reset_work_cleanup(struct mt792x_dev *dev)
 	/* Every caller is tearing the device down. A control request that
 	 * fails from here on must not queue the work again.
 	 */
-	disable_work_sync(&dev->usb_reset_work);
-	atomic_set(&dev->usb_reset_pending, 0);
+	disable_delayed_work_sync(&dev->usb_reset_work);
+	atomic_set(&dev->usb_reset_pending, 1);
 }
 EXPORT_SYMBOL_GPL(mt792xu_reset_work_cleanup);
 
@@ -512,6 +696,12 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 	if (!dev)
 		return;
 
+	/* The USB reset may still be waiting to run. Do not let it run while
+	 * this function waits for the other works: it could reset the device
+	 * that is probed next.
+	 */
+	mt792xu_reset_work_cleanup(dev);
+
 	/* A chip reset that succeeds during the teardown would start mac_work
 	 * again, and nothing else would cancel it before the device is freed.
 	 * Wait for a running reset and reject the resets that an MCU timeout
@@ -527,7 +717,6 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 
 	cancel_work_sync(&dev->init_work);
 	mt76_worker_disable(&dev->mt76.tx_worker);
-	mt792xu_reset_work_cleanup(dev);
 
 	/* Even if the init work did not run, probe has submitted the RX
 	 * URBs, so the queues have to be torn down.
@@ -555,6 +744,27 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 }
 EXPORT_SYMBOL_GPL(mt792xu_disconnect);
 
+static int __init mt792xu_init(void)
+{
+	usb_register_notify(&mt792xu_usb_nb);
+
+	return 0;
+}
+module_init(mt792xu_init);
+
+static void __exit mt792xu_exit(void)
+{
+	struct mt792xu_reset_rec *rec, *tmp;
+
+	usb_unregister_notify(&mt792xu_usb_nb);
+
+	list_for_each_entry_safe(rec, tmp, &mt792xu_reset_recs, list) {
+		list_del(&rec->list);
+		kfree(rec);
+	}
+}
+module_exit(mt792xu_exit);
+
 MODULE_DESCRIPTION("MediaTek MT792x USB helpers");
 MODULE_LICENSE("Dual BSD/GPL");
 MODULE_AUTHOR("Lorenzo Bianconi <lorenzo@kernel.org>");

-- 
2.56.1

