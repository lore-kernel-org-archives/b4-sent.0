From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 14 Dec 2026 17:26:03 +0000
Subject: [PATCH wpan v2 3/3] mac802154: Hold the RTNL while the scan worker
 restarts the device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-wpan-v2-3-c4688fefa57a@gmail.com>
References: <20261214-wpan-v2-0-c4688fefa57a@gmail.com>
In-Reply-To: <20261214-wpan-v2-0-c4688fefa57a@gmail.com>
To: alex.aring@gmail.com, miquel.raynal@bootlin.com
Cc: linux-wpan@vger.kernel.org, pabeni@redhat.com, edumazet@kernel.org, 
 andrew+netdev@lunn.ch, davem@davemloft.net, linux-kernel@vger.kernel.org, 
 michael.hennerich@analog.com, horms@kernel.org, netdev@vger.kernel.org, 
 kuba@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269161; l=3834;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=deo33XrQwZSzMc+mjbvspEBBsgGxoG2lU4H7QSxfQxg=;
 b=XCRs+R6pGjoTvvYhy8IfWvucnigktcAoKAP8kcW+aNsxnItkhcPsKrRatT/tkg0HkdS2tdvQL
 /R6MGnPmdM5C4SKue0WaHnnmOSdBqQbSMTEINEbY8Z0FuK+c/GaBzll
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

mac802154_scan_worker() stops the device without the RTNL, and then
takes the RTNL separately to set the channel and to start the device.
Aborting a scan runs mac802154_scan_cleanup_locked() under the RTNL.
That function does not wait for a running worker, and it also stops and
starts the device. The two can mix in several ways:

 - Both call drv_stop() at the same time, so a driver that disables its
   interrupt in stop() disables it twice.

 - The cleanup starts the device after the worker has stopped it, and
   the worker then starts it again.

 - The worker runs once more after the cleanup has started the device.
   It stops the device, finds that there is no scan request and
   returns. The interface is up, but the device stays stopped.

Take the RTNL before stopping the device and release it after starting
it again. Return before drv_stop() if the scan was aborted in the
meantime.

The only place that waits for this work is ieee802154_unregister_hw(),
which does not hold the RTNL at that point.

Fixes: 57588c71177f ("mac802154: Handle passive scanning")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 net/mac802154/scan.c | 19 ++++++++++++++-----
 1 file changed, 14 insertions(+), 5 deletions(-)

diff --git a/net/mac802154/scan.c b/net/mac802154/scan.c
index b590cfb70dac..12a2e96304e5 100644
--- a/net/mac802154/scan.c
+++ b/net/mac802154/scan.c
@@ -181,6 +181,17 @@ void mac802154_scan_worker(struct work_struct *work)
 	u8 page, channel;
 	int ret;
 
+	/* Keep the rtnl until the device is started again, so that aborting the
+	 * scan cannot stop and start the device in between.
+	 */
+	rtnl_lock();
+
+	/* The scan was aborted and the device is already restarted */
+	if (!mac802154_is_scanning(local)) {
+		rtnl_unlock();
+		return;
+	}
+
 	/* Ensure the device receiver is turned off when changing channels
 	 * because there is no atomic way to change the channel and know on
 	 * which one a beacon might have been received.
@@ -193,6 +204,7 @@ void mac802154_scan_worker(struct work_struct *work)
 	scan_req = rcu_dereference(local->scan_req);
 	if (unlikely(!scan_req)) {
 		rcu_read_unlock();
+		rtnl_unlock();
 		return;
 	}
 
@@ -201,6 +213,7 @@ void mac802154_scan_worker(struct work_struct *work)
 	/* Wait an arbitrary amount of time in case we cannot use the device */
 	if (local->suspended || !ieee802154_sdata_running(sdata)) {
 		rcu_read_unlock();
+		rtnl_unlock();
 		queue_delayed_work(local->mac_wq, &local->scan_work,
 				   msecs_to_jiffies(1000));
 		return;
@@ -232,9 +245,7 @@ void mac802154_scan_worker(struct work_struct *work)
 	rcu_read_unlock();
 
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
@@ -271,7 +281,6 @@ void mac802154_scan_worker(struct work_struct *work)
 	return;
 
 end_scan:
-	rtnl_lock();
 	mac802154_scan_cleanup_locked(local, sdata, false);
 	rtnl_unlock();
 	netdev_put(sdata->dev, &dev_tracker);

-- 
2.34.1

