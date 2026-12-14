From: Bin Luo <luob87709@gmail.com>
To: Alexander Aring <alex.aring@gmail.com>, 
 Stefan Schmidt <stefan@datenfreihafen.org>, 
 Miquel Raynal <miquel.raynal@bootlin.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Simon Horman <horms@kernel.org>, linux-wpan@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH net] mac802154: disable beacon and scan work synchronously
 during teardown
Date: Mon, 14 Dec 2026 17:17:00 +0800
Message-ID: <20261214091700.500-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797239820; l=3523;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=/wFL8XZP8MwzKUD1SnqxigOJfJYcnuzSGn+TBJazg7M=;
 b=SUtJtKTwnYUCPzJzKSxLbay/flpgodoEEnn/VXK+Z6KDLnJjKhCp+uBL6FLkFvQ47gvC4+wHP
 wqKCL6BeHyyB25CUBS/D1sSG5wsI2JHBN8MduUrLnpVIlQS0PHY/9E4
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

mac802154_stop_beacons_locked() uses cancel_delayed_work(), which does
not wait for a currently running mac802154_beacon_worker().  While
ieee802154_unregister_hw() holds RTNL in ieee802154_remove_interfaces(),
an in-flight mac802154_beacon_worker() can be blocked waiting on RTNL
inside mac802154_transmit_beacon().  Once ieee802154_unregister_hw()
releases RTNL, the worker resumes and unconditionally re-arms
local->beacon_work for local->beacon_interval.

Commit f89a03c1e1db ("mac802154: Cancel scan work synchronously during
hardware teardown") added cancel_delayed_work_sync(&local->scan_work) to
ieee802154_unregister_hw(), but missed local->beacon_work.  Because
destroy_workqueue(local->mac_wq) does not cancel pending delayed-work
timers, ieee802154_free_hw() then frees struct ieee802154_local while
local->beacon_work.timer is still active, triggering:

  ODEBUG: free active (active state 0) object: ... object type: timer_list
          hint: mac802154_beacon_worker+0x0/0x990
  WARNING: lib/debugobjects.c:629 at debug_print_object+0x189/0x2a0
  Call Trace:
   debug_check_no_obj_freed+0x4b7/0x600
   kfree+0x2db/0x530
   device_release+0xc8/0x240
   kobject_put+0x14d/0x280
   hwsim_del_radio_nl+0x136/0x1d0

Use disable_delayed_work_sync() for both local->scan_work and
local->beacon_work in ieee802154_unregister_hw() before destroying
local->mac_wq, so neither delayed work can remain armed or be re-queued
(including by a concurrently running mac802154_rx_mac_cmd_worker()).
Also check mac802154_is_beaconing(local) before re-queueing in
mac802154_beacon_worker() so stopping beacons does not schedule an extra
delayed tick.

Fixes: 3accf4762734 ("mac802154: Handle basic beaconing")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/mac802154/main.c | 3 ++-
 net/mac802154/scan.c | 8 +++++---
 2 files changed, 7 insertions(+), 4 deletions(-)

diff --git a/net/mac802154/main.c b/net/mac802154/main.c
index ba6311e98c8b..4a065171aa96 100644
--- a/net/mac802154/main.c
+++ b/net/mac802154/main.c
@@ -285,7 +285,8 @@ void ieee802154_unregister_hw(struct ieee802154_hw *hw)
 
 	rtnl_unlock();
 
-	cancel_delayed_work_sync(&local->scan_work);
+	disable_delayed_work_sync(&local->scan_work);
+	disable_delayed_work_sync(&local->beacon_work);
 
 	destroy_workqueue(local->mac_wq);
 	destroy_workqueue(local->workqueue);
diff --git a/net/mac802154/scan.c b/net/mac802154/scan.c
index b590cfb70dac..63825abd19c4 100644
--- a/net/mac802154/scan.c
+++ b/net/mac802154/scan.c
@@ -434,8 +434,9 @@ void mac802154_beacon_worker(struct work_struct *work)
 	/* Wait an arbitrary amount of time in case we cannot use the device */
 	if (local->suspended || !ieee802154_sdata_running(sdata)) {
 		rcu_read_unlock();
-		queue_delayed_work(local->mac_wq, &local->beacon_work,
-				   msecs_to_jiffies(1000));
+		if (mac802154_is_beaconing(local))
+			queue_delayed_work(local->mac_wq, &local->beacon_work,
+					   msecs_to_jiffies(1000));
 		netdev_put(sdata->dev, &dev_tracker);
 		return;
 	}
@@ -451,7 +452,8 @@ void mac802154_beacon_worker(struct work_struct *work)
 		dev_err(&sdata->dev->dev,
 			"Beacon could not be transmitted (%d)\n", ret);
 
-	if (interval < IEEE802154_ACTIVE_SCAN_DURATION)
+	if (interval < IEEE802154_ACTIVE_SCAN_DURATION &&
+	    mac802154_is_beaconing(local))
 		queue_delayed_work(local->mac_wq, &local->beacon_work,
 				   local->beacon_interval);
 	netdev_put(sdata->dev, &dev_tracker);
-- 
2.43.0


