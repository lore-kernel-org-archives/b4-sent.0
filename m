From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 16:05:11 -0500
Subject: [PATCH mt76 v2 1/3] wifi: mt76: mt792x: limit the USB device
 resets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-a80ea67b-v2-1-1153167fdeba@proton.me>
References: <20261218-b4-disp-a80ea67b-v2-0-1153167fdeba@proton.me>
In-Reply-To: <20261218-b4-disp-a80ea67b-v2-0-1153167fdeba@proton.me>
To: Lorenzo Bianconi <lorenzo@kernel.org>, 
 Ryder Lee <ryder.lee@mediatek.com>, Felix Fietkau <nbd@nbd.name>
Cc: linux-usb@vger.kernel.org, WangYuli <wangyuli@uniontech.com>, 
 Rong Yan <rong.yan@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Shayne Chen <shayne.chen@mediatek.com>, Deren Wu <deren.wu@mediatek.com>, 
 linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Xu Rao <raoxu@uniontech.com>, Hao Zhang <hao.zhang@mediatek.com>, 
 Nelson Yu <nelson.yu@mediatek.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797627910; l=25172;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=jcnZwdrmzKLPzeLUcsx5ZO1cHM4U761Cnv53KFrJlJY=;
 b=b0V8nEU6dFSHzS/yVSJorUM9jYQiPpxwdmNw7RuuqfNzHPesyYKzDZMa91EWE0feq7ksBV5cV
 SPYCxwL4WeGCYBFJzUXpotADGhmtGDY9Ve7Czpt0lwqhbxXHgZrzkEC
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mt792x-usb resets the USB device when its control path stops answering.
A fault that comes back after each probe gets a reset each time, with
no limit, and each one resets the Bluetooth function of a combo device.

Count the resets that the driver asks for, in a record that outlives
the unbind, keyed by the USB device's name. Ask for each one at least
1 s after the error, and not before the device has been bound for 10 s
(60 s for the third). At the next error after three resets, give up
1 s later: print one line and close the interfaces, unless the device
is gone or unbound by then.

The count starts from zero at an error 10 minutes or more after the
last reset request, when mt792x-usb is unloaded, and when the USB core
removes the device while no reset asked for by the driver is still to
be counted. Each teardown disables the reset work first.

Fixes: 161596f033e8 ("wifi: mt76: mt7921u: escalate broken USB transport to device reset")
Fixes: e137e5fd245c ("wifi: mt76: mt792x: stop USB register access after bus hang")
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Test setup as in the cover letter. "Before" is the mt76 tree at
5b05cc15b1f4; "after" adds the fix this series is on top of, the
series, and the two other fixes named in the cover letter. A "test
build" is "after" with one change of v2 undone. Results marked (v1)
are the "before" results of v1's notes, not run again.

The MT7921U model stops answering vendor requests at the same
register read after every SET_CONFIGURATION, so every binding ends in
a control timeout and a USB reset:

  before (v1):  58 resets in 240 s, and they keep coming
  after:        resets 19.5 s, 10.0 s and 61.1 s after each bind (the
                first error 18.4 s after the first bind), then "USB
                transport access failed (-110) after 3 device resets,
                giving up; replug the device to try again", once. No
                reset in the next 180 s

With -EPROTO on the command endpoint after every probe (3/3), the
same with -71: resets 10.0 s, 10.4 s and 62.6 s after each bind (the
timer wheel can make the 60 s wait up to 4 s longer). In all runs of
"after" on this model, each reset was asked for at least 1.004 s
after its error, and each give-up line came 1.005 s to 1.062 s after
the error that gave up.

The give-up with an interface up: the interface is down 14 ms after
the line and stays registered; a scan then gives "Network is down",
and "ip link set up" gives "Input/output error". No kernel report
there, nor with a scan in flight (it returns 16 ms after the line), a
scheduled scan running, two system sleeps (pm_test "devices") after
the line, an unplug 20 ms after it (the next plug works, with no
line), or rmmod 1 ms after it, while the close holds the RTNL. With
the error that gives up in a resume: mac80211's two WARNINGs for
hardware that does not come back (ieee80211_reconfig() and
drv_stop()), then the line once, after tasks are thawed; no reset.

An unplug can end a transfer with -EPROTO before the USB core sees
it. So the give-up waits 1 s after the error, as a reset does, and
then does nothing for a device that is gone. With the model unplugged
200 ms after the error that gives up: no line, the reset work closes
no interface, and the next plug works. v1, and a test build that
gives up at once: the line and the close about 1 ms after the error.

On the MT7925U model, with -EPROTO on a vendor request in each
binding: three resets, then the line once, 1.04 s after the fourth
error. After a replug, a new error gets a reset 1.04 s after it. With
the unplug 200 ms after the error that gives up: no line, no run of
the reset work, and a scan on the next plug ends.

What clears the count. An unplug and a plug after the give-up: three
resets again (10.2 s, 10.4 s and 61.1 s after each bind), then the
line. It is cleared too when the interface was unbound in sysfs
before the unplug (the next reset 10.3 s after the bind, no line),
and when the host controller is bound again (the same name and
address; three resets, then the line). mt792x-usb unloaded and loaded
again: the next reset 10.2 s after the bind. 10 minutes from the last
reset request: with two resets counted, an error 540 s after the
third bind gets the third reset, and the next error gives the line.
An error at 660 s instead gets a reset 1.01 s after it, and the next
binding's reset waits until 10.1 s after its bind, as after one reset.

Unbind and bind in sysfs do not clear it (by reading). In the run the
model still does not answer after the give-up (a rebind does not
configure it again): the new probe's first vendor request times out,
the probe fails with -5, no reset. No line either: the give-up waits
1 s, and the probe's error path cancels it; v1 printed the line here.
With three resets counted and 610 s of work before the unbind and
bind, the next error (626 s after the last request) gets a reset.

When a reset fails, the USB core removes the device and enumerates it
again. With the model enumerated again at each reset, v1 cleared the
count there: 21 resets in 240 s, no line (v1's notes; the same with a
test build of v2 that clears it at every removal). v2 keeps the count
while a reset that the driver asked for is still to be counted: three
resets, each with a new address, then the line, and no reset in the
next 180 s. One error only, healed by the new enumeration: one reset,
then 200 frames.

An unplug after the driver asked for the reset, and before the reset
unbinds the driver, is not counted: the teardown sees that the device
is gone and does not count the request. In the run, the driver asks
for the third reset while a test module holds the USB device lock for
6 s. The model is unplugged 100 ms later and plugged in again 5 s after
that. The reset does not run (the USB core's lock call returns -19),
and the next error gets a reset 10.0 s after the bind. A test build
without that step: the line at that error, no reset.

An unplug while the USB core's reset runs, after the driver's
disconnect has returned, is seen by no binding. Unplugged 200 ms
after the third reset began and plugged in again 5 s or 70 s later,
the device keeps the count: the line at its first error, no reset.
The line then asks for a replug that was just done; the next replug
starts from zero. The test build that clears the count at every
removal: a reset at that error.

While a reset waits, the bus stays marked hung, up to about a minute.
The third reset due in a 50 s system sleep, the interface up: no
reset in the sleep, the two WARNINGs named above at the resume, then
the reset once when tasks are thawed, and a new interface.

v2's disconnects disable the reset work first. v1's disabled it only
after they waited for their own works [1], so a reset that came due
then was asked for, dropped by the USB core and counted. In the run,
the interface is unbound in sysfs 9.9 s after the bind, just before
its reset is due at 10 s (a lab delay of 0.8 s comes before
mt7921u_disconnect() waits for the scan work). It is then bound again,
and the error comes after every probe. v1: the USB core drops that
reset (-4), and the line comes after two resets. v2: no reset asked
for in the unbind, the line after three. mt7925u: by reading. The
probe error paths now disable the reset work before they free the
queues; by reading that is not a fix, as the work waits at least 1 s.

No kernel report in a plain run (plug, up, a scan, 200 frames, down,
up, unplug). On both models, no BUG, KASAN or lockdep report, and
lockdep was still on at the end of each run. No WARNING either,
except mac80211's two in the three MT7921U runs where a resume meets
a hung bus (two above, one in 2/3's notes).

Why a record outside struct mt792x_dev: the driver has no pre_reset
and post_reset, so each reset unbinds it. With them, a count in struct
mt792x_dev would survive a reset that works, but not one that fails:
the USB core then removes the device. r8152 has both, and clears its
count at a register access that works; every probe here has such
accesses, so a success cannot clear the count. The record, keyed by
the device's name, follows iwlwifi's restart_data_list. Where three,
60 s and 10 minutes (v1's 600 s) come from: as in v1's notes. The
record is cleared, not freed, at the removal: when the USB device's
own driver is unbound in sysfs, the notifier runs while a binding can
still point to the record. Records, one for each device name, are
freed when mt792x-usb is unloaded.

What the limit costs, and where it does not hold, by reading except
where a run above shows it:

  - A device that each reset heals is given up on if it fails four
    times, each less than 10 minutes after the request before it.
    One error after 15 s of work: the reset 1.06 s after it, 200
    frames on the new interface, no line.
  - Each reset waits at least 1 s, and until the device has been
    bound for 10 s (60 s for the third), while the unpatched tree
    resets at once. Each data transfer that fails meanwhile gives a
    "tx urb failed" line.
  - The count is of requests: one that the USB core drops is still
    counted, for example one made just before the USB device's own
    driver is unbound in sysfs [1]. The work makes none if it finds
    the interface being unbound or the device gone.
  - A device that stays dead after a reset keeps the count across a
    replug. One that drops off the bus by itself starts from zero
    each time: no limit, but each reset waits for 10 s of binding.
  - The USB core sends no removal for a device with no driver of its
    own bound (the "usb" driver unbound in sysfs, or usbip-host): the
    record keeps its count for the next device of that name.
  - Unloading mt7921u alone does not clear the count. A device that
    comes back under another name, for example on the USB 2 bus after
    a SuperSpeed reset, gets a new record. If the record cannot be
    allocated, the resets are spaced out but not counted.

Not tested: this patch on a real adapter. A 32-bit kernel. A station
that is associated at the give-up (the model cannot associate).
WoWLAN.

Changes in v2: in the cover letter (the lines that start with 1/3).
v1: https://lore.kernel.org/all/20261218-b4-disp-1d164c1d-v1-1-3e4a4e9c9e3a@proton.me/

[1] https://sashiko.dev/#/patchset/20261218-b4-disp-1d164c1d-v1-0-3e4a4e9c9e3a@proton.me?part=1
---
 drivers/net/wireless/mediatek/mt76/mt7921/usb.c |   9 +-
 drivers/net/wireless/mediatek/mt76/mt7925/usb.c |   8 +-
 drivers/net/wireless/mediatek/mt76/mt792x.h     |   6 +-
 drivers/net/wireless/mediatek/mt76/mt792x_usb.c | 269 ++++++++++++++++++++++--
 4 files changed, 275 insertions(+), 17 deletions(-)

diff --git a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
index eb1038925ee5..1e74c63c9910 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7921/usb.c
@@ -253,8 +253,8 @@ static int mt7921u_probe(struct usb_interface *usb_intf,
 	return 0;
 
 error:
-	mt76u_queues_deinit(&dev->mt76);
 	mt792xu_reset_work_cleanup(dev);
+	mt76u_queues_deinit(&dev->mt76);
 
 	usb_set_intfdata(usb_intf, NULL);
 
@@ -339,6 +339,13 @@ static void mt7921u_disconnect(struct usb_interface *usb_intf)
 	struct mt792x_dev *dev = usb_get_intfdata(usb_intf);
 
 	if (dev) {
+		/* The USB reset work may still be waiting to run. Disable it
+		 * before the teardown: once the driver has given up, it would
+		 * close the interfaces, and the reset record must not change
+		 * after the cleanup has read the device's state.
+		 */
+		mt792xu_reset_work_cleanup(dev);
+
 		/* Same steps as PCIe and SDIO on removal. Reject unsolicited
 		 * MCU events, then stop the work and the timer that earlier
 		 * events armed. Free the scan events still queued.
diff --git a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
index f1dffb5dddac..8c17f2f6331c 100644
--- a/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
+++ b/drivers/net/wireless/mediatek/mt76/mt7925/usb.c
@@ -269,8 +269,8 @@ static int mt7925u_probe(struct usb_interface *usb_intf,
 	return 0;
 
 error:
-	mt76u_queues_deinit(&dev->mt76);
 	mt792xu_reset_work_cleanup(dev);
+	mt76u_queues_deinit(&dev->mt76);
 
 	usb_set_intfdata(usb_intf, NULL);
 
@@ -370,6 +370,12 @@ static void mt7925u_disconnect(struct usb_interface *usb_intf)
 	 * to go before it rather than after mt76_unregister_device() as on PCI.
 	 */
 	if (dev) {
+		/* The USB reset work may still be waiting to run. Disable it
+		 * before the teardown: once the driver has given up, it would
+		 * close the interfaces, and the reset record must not change
+		 * after the cleanup has read the device's state.
+		 */
+		mt792xu_reset_work_cleanup(dev);
 		cancel_work_sync(&dev->nan_deferred_work);
 		cancel_work_sync(&dev->clear_airtime_work);
 	}
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x.h b/drivers/net/wireless/mediatek/mt76/mt792x.h
index 2ece85a0022b..97a77c88095b 100644
--- a/drivers/net/wireless/mediatek/mt76/mt792x.h
+++ b/drivers/net/wireless/mediatek/mt76/mt792x.h
@@ -453,8 +453,12 @@ struct mt792x_dev {
 	wait_queue_head_t wait;
 
 	struct work_struct init_work;
-	struct work_struct usb_reset_work;
+	struct delayed_work usb_reset_work;
+	u64 usb_probe_jiffies;
+	struct mt792xu_reset_rec *usb_reset_rec;
 	atomic_t usb_reset_pending;
+	int usb_reset_err;
+	bool usb_reset_stop;
 
 	u8 fw_debug;
 	u8 fw_features;
diff --git a/drivers/net/wireless/mediatek/mt76/mt792x_usb.c b/drivers/net/wireless/mediatek/mt76/mt792x_usb.c
index 024d0989caa8..9a3ef25c26b6 100644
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
@@ -13,6 +21,135 @@
 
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
+ * device. The record is cleared when the USB core reports the device
+ * removed, unless this driver asked for a reset that no probe has
+ * followed yet: a reset that fails makes the USB core enumerate the
+ * device again, and the next probe counts it. Records are freed when
+ * the module is unloaded: there is one per device name.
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
+	/* This driver asked for a reset that no probe has followed yet: the
+	 * next probe counts it. A stuck device can take a long time to be
+	 * enumerated again. The count is forgotten at the first error that
+	 * comes MT792X_USB_RESET_OK_TIME or more after the request. A
+	 * request that the USB core dropped counts the same way.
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
+	/* The next device bound under this name starts from zero, unless a
+	 * reset asked for by this driver is still to be counted.
+	 */
+	mutex_lock(&mt792xu_reset_lock);
+	rec = mt792xu_reset_rec_find(dev_name(&udev->dev));
+	if (rec && !rec->issued)
+		rec->count = 0;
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
+	/* An error MT792X_USB_RESET_OK_TIME or more after the last reset was
+	 * asked for is a new failure: the earlier resets are forgotten. Time
+	 * asleep counts.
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
@@ -25,32 +162,95 @@ static int mt792xu_read32(struct mt76_dev *dev, u32 addr, void *buf)
 static void mt792xu_reset_work(struct work_struct *work)
 {
 	struct mt792x_dev *dev =
-		container_of(work, struct mt792x_dev, usb_reset_work);
+		container_of(work, struct mt792x_dev, usb_reset_work.work);
 	struct usb_interface *usb_intf = to_usb_interface(dev->mt76.dev);
 
 	/* usb_reset_pending stays set: the device is reset at most once for
 	 * each binding. The USB core does not cancel the interface's reset
 	 * when the driver is unbound, so a second request could reset the
-	 * device that is probed next. The next probe starts with the flag
-	 * clear.
+	 * device that is probed next. Once the driver has given up, it
+	 * prints that and closes the interfaces instead, but only for a
+	 * device that is still attached; closing them also ends a scan in
+	 * flight.
 	 */
-	if (usb_intf && usb_get_intfdata(usb_intf) == dev)
+	if (dev->usb_reset_stop) {
+		if (interface_to_usbdev(usb_intf)->state ==
+		    USB_STATE_NOTATTACHED)
+			return;
+
+		dev_err(dev->mt76.dev,
+			"USB transport access failed (%d) after %u device resets, giving up; replug the device to try again\n",
+			dev->usb_reset_err,
+			(unsigned int)ARRAY_SIZE(mt792xu_reset_wait));
+		rtnl_lock();
+		cfg80211_shutdown_all_interfaces(mt76_hw(dev)->wiphy);
+		rtnl_unlock();
+		return;
+	}
+
+	if (usb_intf && usb_get_intfdata(usb_intf) == dev &&
+	    usb_intf->condition != USB_INTERFACE_UNBINDING &&
+	    usb_intf->condition != USB_INTERFACE_UNBOUND &&
+	    interface_to_usbdev(usb_intf)->state != USB_STATE_NOTATTACHED) {
+		if (dev->usb_reset_rec) {
+			mutex_lock(&mt792xu_reset_lock);
+			dev->usb_reset_rec->reset_time =
+				ktime_get_boottime_seconds();
+			dev->usb_reset_rec->issued = true;
+			mutex_unlock(&mt792xu_reset_lock);
+		}
+		dev_warn(dev->mt76.dev,
+			 "USB transport access failed (%d), queueing device reset\n",
+			 dev->usb_reset_err);
 		usb_queue_reset_device(usb_intf);
+	}
 }
 
 static void mt792xu_queue_usb_reset(struct mt792x_dev *dev, int err)
 {
+	u64 up = get_jiffies_64() - dev->usb_probe_jiffies;
+	unsigned long delay = 0;
+	unsigned int count;
+
+	might_sleep();
+
+	if (atomic_xchg(&dev->usb_reset_pending, 1))
+		return;
+
+	dev->usb_reset_err = err;
+
+	/* A USB reset probes the device again. If the error comes back each
+	 * time, wait before each reset, longest before the last, and then
+	 * stop. usb_reset_pending stays set, so the driver asks for the reset,
+	 * or gives up, once.
+	 */
+	count = mt792xu_reset_count(dev);
+	if (count >= ARRAY_SIZE(mt792xu_reset_wait)) {
+		/* Close the interfaces from the work: this caller may hold
+		 * the wiphy lock or the device mutex.
+		 */
+		dev->usb_reset_stop = true;
+		queue_delayed_work(system_freezable_wq, &dev->usb_reset_work,
+				   HZ);
+		return;
+	}
+
+	if (up < mt792xu_reset_wait[count])
+		delay = mt792xu_reset_wait[count] - up;
+
+	/* An unplug can show up as a failed transfer before the USB core
+	 * sees it. Wait at least a second, so that the disconnect cancels
+	 * the work first.
+	 */
+	delay = max_t(unsigned long, delay, HZ);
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
-		dev_warn(dev->mt76.dev,
-			 "USB transport access failed (%d), queueing device reset\n",
-			 err);
+	queue_delayed_work(system_freezable_wq, &dev->usb_reset_work, delay);
 }
 
 static u32 mt792xu_bus_hung_rr(struct mt76_dev *mdev, u32 offset)
@@ -108,7 +308,13 @@ static void mt792xu_ctrl_timeout(struct mt76_dev *mdev, int err)
 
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
@@ -116,11 +322,23 @@ EXPORT_SYMBOL_GPL(mt792xu_reset_work_init);
 
 void mt792xu_reset_work_cleanup(struct mt792x_dev *dev)
 {
+	struct usb_interface *usb_intf = to_usb_interface(dev->mt76.dev);
+
 	/* Every caller is tearing the device down. A control request that
 	 * fails from here on must not queue the work again.
 	 */
 	atomic_set(&dev->usb_reset_pending, 1);
-	disable_work_sync(&dev->usb_reset_work);
+	disable_delayed_work_sync(&dev->usb_reset_work);
+
+	/* An unplugged device: a reset asked for just before is not counted,
+	 * so the device plugged in next starts from zero.
+	 */
+	if (dev->usb_reset_rec &&
+	    interface_to_usbdev(usb_intf)->state == USB_STATE_NOTATTACHED) {
+		mutex_lock(&mt792xu_reset_lock);
+		dev->usb_reset_rec->issued = false;
+		mutex_unlock(&mt792xu_reset_lock);
+	}
 }
 EXPORT_SYMBOL_GPL(mt792xu_reset_work_cleanup);
 
@@ -513,6 +731,9 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 {
 	struct mt792x_dev *dev = usb_get_intfdata(usb_intf);
 
+	/* The callers have disabled the USB reset work:
+	 * mt792xu_reset_work_cleanup().
+	 */
 	if (!dev)
 		return;
 
@@ -531,7 +752,6 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
 
 	cancel_work_sync(&dev->init_work);
 	mt76_worker_disable(&dev->mt76.tx_worker);
-	mt792xu_reset_work_cleanup(dev);
 
 	/* Even if the init work did not run, probe has submitted the RX
 	 * URBs, so the queues have to be torn down.
@@ -559,6 +779,27 @@ void mt792xu_disconnect(struct usb_interface *usb_intf)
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

