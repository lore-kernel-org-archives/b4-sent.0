From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 30 Dec 2026 07:44:03 +0000
Subject: [PATCH wpan v4] mac802154: Fix unbalanced stop and start calls
 during a scan
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-wpan-v4-1-ef9a7df5baec@gmail.com>
X-B4-Tracking: v=1; b=H4sIAEK2NGsC/yWMyw5AMBQFf0XOWhPq7VfEgrq4FiWtVyL+XbGcy
 WQuWDJMFqV3wdDOlmftIPY9qLHRAwnuHEMGMg1lFIhjabRIVJZ3caL6LCrg0sVQz+e3qfAWqH9
 rt3Yitb4H3PcDTDYt324AAAA=
X-Change-ID: 20261230-wpan-5c78d45cf739
To: alex.aring@gmail.com, miquel.raynal@bootlin.com
Cc: netdev@vger.kernel.org, horms@kernel.org, linux-wpan@vger.kernel.org, 
 pabeni@redhat.com, davem@davemloft.net, kuba@kernel.org, willemb@google.com, 
 edumazet@kernel.org, andrew+netdev@lunn.ch, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798616643; l=8260;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=JVdYXFkgANsh82C50zbH4WG1vxoOpThaNhQzXUmCDUU=;
 b=4SNP6nJxB1vlJsIWtMLyxx4X4NEwTBi8Q9vN3O+PWR66qwjGVr7aVCnX4iUS/uso+jONVEFma
 rGPg1CpQk/VBgc3rFN1/gUv1Yp7mtzNetplQaFmuNLNoqgdgfEJxkdl
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

Several drivers, such as at86rf230, adf7242 and mcr20a, disable their
interrupt in stop() and enable it in start(), so the two calls must be
balanced. During a scan they are not:

 - When no channel is left, mac802154_scan_worker() has already called
   drv_stop(), and mac802154_scan_cleanup_locked() calls it again before
   its single drv_start(). With these drivers, the interrupt stays
   disabled after a scan that runs to its end.

 - The worker calls drv_stop() without the RTNL. When the scan is
   aborted, the cleanup runs under the RTNL and also stops and starts the
   device, and the two can mix. For example, the worker can stop the
   device once more after the cleanup has started it, and then return
   because the scan request is gone.

drv_start() sets local->started before it calls the driver's start(), and
drv_stop() clears it after stopping the device. Return early from
drv_stop() if it is not set, so that stop() is not called twice without a
start() in between.

The scan worker is the only caller of drv_stop() that does not hold the
RTNL. Take it there too, but do not hold it across synchronize_net().
Instead, check the state again after taking it back: if the scan was
aborted, the cleanup has already restarted the device and the worker must
leave it alone. If the device was restarted for another reason, retry
from the beginning.

Also check that the scanning interface is running before stopping the
device, not after.

Found with a static analysis tool and checked by hand.

Fixes: 57588c71177f ("mac802154: Handle passive scanning")
Cc: stable@vger.kernel.org
Reported-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Tested in QEMU with mac802154_hwsim, on two CPUs with KASAN and lockdep.
For the test I changed hwsim to count enables in start() and disables in
stop(), as a driver with an interrupt would, and added a delay where the
worker does not hold the RTNL. I tested:

 - complete scans, passive and active;
 - a start() that fails during a scan, after it has enabled the
   interrupt and without disabling it again;
 - during that delay: an abort, an abort followed by a new scan, an
   interface down, and a suspend/resume;
 - 45 seconds of random aborts, new scans and interface down/up.

Without the patch, the count is wrong in all of these except the failed
start(). With the patch, it is right in all of them, and KASAN and
lockdep report nothing. I don't have the hardware.

Changes in v4:
- New approach. v2 held the RTNL across synchronize_net(), and v3 only
  added the check to drv_stop(), which made some aborts worse than
  before (Sashiko, Jakub). Now all callers of drv_stop() hold the RTNL,
  and the worker checks the state again after dropping it.
- Drop Miquel's Reviewed-by, as the patch is different now.
- Drop patch 2 (cleanup after a failed start). It did not undo all of
  the hardware state, and this patch does not need it.

v3: https://lore.kernel.org/linux-wpan/20261217-wpan-v3-0-dd4004475a78@gmail.com/
v2: https://lore.kernel.org/linux-wpan/20261214-wpan-v2-0-c4688fefa57a@gmail.com/
v1: https://lore.kernel.org/linux-wpan/20261212-ieee802154-start-v1-0-ef74692a0b69@gmail.com/
---
 net/mac802154/driver-ops.h |  5 ++++
 net/mac802154/scan.c       | 69 ++++++++++++++++++++++++++++------------------
 2 files changed, 47 insertions(+), 27 deletions(-)

diff --git a/net/mac802154/driver-ops.h b/net/mac802154/driver-ops.h
index a7af3f0ddb3e..cbd084757166 100644
--- a/net/mac802154/driver-ops.h
+++ b/net/mac802154/driver-ops.h
@@ -215,6 +215,11 @@ static inline int drv_start(struct ieee802154_local *local,
 static inline void drv_stop(struct ieee802154_local *local)
 {
 	might_sleep();
+	ASSERT_RTNL();
+
+	/* The scan worker may have stopped the device already */
+	if (!local->started)
+		return;
 
 	trace_802154_drv_stop(local);
 	local->ops->stop(&local->hw);
diff --git a/net/mac802154/scan.c b/net/mac802154/scan.c
index b590cfb70dac..65b2c909a117 100644
--- a/net/mac802154/scan.c
+++ b/net/mac802154/scan.c
@@ -181,38 +181,55 @@ void mac802154_scan_worker(struct work_struct *work)
 	u8 page, channel;
 	int ret;
 
+	rtnl_lock();
+	scan_req = rtnl_dereference(local->scan_req);
+	if (!scan_req) {
+		rtnl_unlock();
+		return;
+	}
+
+	/* Wait an arbitrary amount of time in case we cannot use the device */
+	sdata = IEEE802154_WPAN_DEV_TO_SUB_IF(scan_req->wpan_dev);
+	if (local->suspended || !ieee802154_sdata_running(sdata))
+		goto retry_later;
+
 	/* Ensure the device receiver is turned off when changing channels
 	 * because there is no atomic way to change the channel and know on
 	 * which one a beacon might have been received.
 	 */
 	drv_stop(local);
+	rtnl_unlock();
+
 	synchronize_net();
 	mac802154_flush_queued_beacons(local);
 
-	rcu_read_lock();
-	scan_req = rcu_dereference(local->scan_req);
-	if (unlikely(!scan_req)) {
-		rcu_read_unlock();
+	rtnl_lock();
+
+	/* The scan may have been aborted while the rtnl was not held. In this
+	 * case the device has been restarted already.
+	 */
+	scan_req = rtnl_dereference(local->scan_req);
+	if (!scan_req) {
+		rtnl_unlock();
 		return;
 	}
 
+	/* A resume, or an abort followed by a new scan, may have restarted the
+	 * device. Retry from the beginning, so that it is stopped and the
+	 * queued beacons are flushed again.
+	 */
 	sdata = IEEE802154_WPAN_DEV_TO_SUB_IF(scan_req->wpan_dev);
-
-	/* Wait an arbitrary amount of time in case we cannot use the device */
-	if (local->suspended || !ieee802154_sdata_running(sdata)) {
-		rcu_read_unlock();
-		queue_delayed_work(local->mac_wq, &local->scan_work,
-				   msecs_to_jiffies(1000));
-		return;
-	}
+	if (local->suspended || !ieee802154_sdata_running(sdata) ||
+	    local->started)
+		goto retry_later;
 
 	/*
-	 * sdata->dev is dereferenced below after rcu_read_unlock() and outside
-	 * the rtnl, and a concurrent DEL_INTERFACE / PHY teardown can free it
-	 * asynchronously from netdev_run_todo(). Pin it with a reference taken
-	 * while the RCU read lock is still held, and drop it at every exit.
+	 * sdata->dev is dereferenced below after rtnl_unlock(), and a concurrent
+	 * DEL_INTERFACE / PHY teardown can free it asynchronously from
+	 * netdev_run_todo(). Pin it with a reference taken while the rtnl is
+	 * still held, and drop it at every exit.
 	 */
-	netdev_hold(sdata->dev, &dev_tracker, GFP_ATOMIC);
+	netdev_hold(sdata->dev, &dev_tracker, GFP_KERNEL);
 
 	wpan_phy = scan_req->wpan_phy;
 	scan_req_type = scan_req->type;
@@ -223,18 +240,12 @@ void mac802154_scan_worker(struct work_struct *work)
 	channel = local->scan_channel;
 	do {
 		ret = mac802154_scan_find_next_chan(local, scan_req, page, &channel);
-		if (ret) {
-			rcu_read_unlock();
+		if (ret)
 			goto end_scan;
-		}
 	} while (!ieee802154_chan_is_valid(scan_req->wpan_phy, page, channel));
 
-	rcu_read_unlock();
-
 	/* Bypass the stack on purpose when changing the channel */
-	rtnl_lock();
 	ret = drv_set_channel(local, page, channel);
-	rtnl_unlock();
 	if (ret) {
 		dev_err(&sdata->dev->dev,
 			"Channel change failure during scan, aborting (%d)\n", ret);
@@ -244,14 +255,13 @@ void mac802154_scan_worker(struct work_struct *work)
 	local->scan_page = page;
 	local->scan_channel = channel;
 
-	rtnl_lock();
 	ret = drv_start(local, IEEE802154_FILTERING_3_SCAN, &local->addr_filt);
-	rtnl_unlock();
 	if (ret) {
 		dev_err(&sdata->dev->dev,
 			"Restarting failure after channel change, aborting (%d)\n", ret);
 		goto end_scan;
 	}
+	rtnl_unlock();
 
 	if (scan_req_type == NL802154_SCAN_ACTIVE) {
 		ret = mac802154_transmit_beacon_req(local, sdata);
@@ -271,10 +281,15 @@ void mac802154_scan_worker(struct work_struct *work)
 	return;
 
 end_scan:
-	rtnl_lock();
 	mac802154_scan_cleanup_locked(local, sdata, false);
 	rtnl_unlock();
 	netdev_put(sdata->dev, &dev_tracker);
+	return;
+
+retry_later:
+	queue_delayed_work(local->mac_wq, &local->scan_work,
+			   msecs_to_jiffies(1000));
+	rtnl_unlock();
 }
 
 int mac802154_trigger_scan_locked(struct ieee802154_sub_if_data *sdata,



