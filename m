From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Sun, 27 Dec 2026 10:10:33 +0000
Subject: [PATCH net] net: bridge: switchdev: continue MDB deletion replay
 on error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-mdb-del-replay-v1-1-b24a991553da@wizle.tech>
X-B4-Tracking: v=1; b=H4sIABjkMGsC/yWM0QrCMAxFf2Xk2aANOMVfER/SNHORrY52E2Xs3
 2318RzOvStkTaYZLs0KSV+W7RkLuF0D0nO8K1ooDHSg1hGdcAwegw6YdBr4g+7ozyIdU0sOymh
 K2tn7d3iFqDPc/jIv/qEy16uaec6KPnGUvqoS7ke2CNv2BSLjvi2SAAAA
X-Change-ID: 20261227-mdb-del-replay-15b8ccfa2621
To: Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, netdev@vger.kernel.org
Cc: bridge@lists.linux.dev, netdev@vger.kernel.org, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Vladimir Oltean <olteanv@gmail.com>, Andrew Lunn <andrew@lunn.ch>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798366234; l=3427;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=HBFPqKTqCnROfzJejKqcGXscZRLSvxvYrL7UGI/nQYk=;
 b=a8A6s/+xcbspAd3b4lCWM+1ha0Sx3opbzxNjg4CO6n+9khkGErYUVZhuxCNBI0xK4iuu5Ykag
 8PU8ZgTIvncB2fgOQQq8W8HVYILi/4xBDY/8Di3tRKsEcclwxCalE/A
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a port stops offloading the bridge, br_switchdev_mdb_replay() replays
the deletion of its port groups and of the host joins to its driver. The
replay stops at the first deletion that fails, and delivers none if it
runs out of memory while it collects them. The port leaves all the same,
as nbp_switchdev_unsync_objs() has no use for the error, so the driver
keeps every entry after the failed one, and nobody deletes them later. On
DSA these also hold references on the entries of the CPU port and of the
DSA links, which then outlive the last member of the group.

Stopping makes sense for additions, where the error fails the offload.
There is nothing to refuse in a deletion, so go on past the ones that
fail, deliver what was collected before an allocation failed, and return
the first error at the end.

Fixes: 7e8c18586daf ("net: bridge: allow the switchdev replay functions to be called for deletion")
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
This was a part of patch 2 of the mdb-pair series [1]. The other part,
the replay with multicast snooping disabled, is dropped: Nikolay
Aleksandrov pointed out that it breaks lan966x and mlxsw.

[1] https://lore.kernel.org/netdev/20261211-mdb-pair-v2-0-fff1f724b311@wizle.tech/
---
 net/bridge/br_switchdev.c | 33 +++++++++++++++++++--------------
 1 file changed, 19 insertions(+), 14 deletions(-)

diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index 10f3aea6a..dafde15d3 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -703,7 +703,7 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 	struct net_bridge *br;
 	unsigned long action;
 	LIST_HEAD(mdb_list);
-	int err = 0;
+	int err = 0, ret;
 
 	ASSERT_RTNL();
 
@@ -740,10 +740,8 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 			err = br_switchdev_mdb_queue_one(&mdb_list, dev, action,
 							 SWITCHDEV_OBJ_ID_HOST_MDB,
 							 mp, br_dev);
-			if (err) {
-				spin_unlock_bh(&br->multicast_lock);
-				goto out_free_mdb;
-			}
+			if (err)
+				goto out_unlock;
 		}
 
 		for (pp = &mp->ports; (p = mlock_dereference(*pp, br)) != NULL;
@@ -754,23 +752,30 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 			err = br_switchdev_mdb_queue_one(&mdb_list, dev, action,
 							 SWITCHDEV_OBJ_ID_PORT_MDB,
 							 mp, dev);
-			if (err) {
-				spin_unlock_bh(&br->multicast_lock);
-				goto out_free_mdb;
-			}
+			if (err)
+				goto out_unlock;
 		}
 	}
 
+out_unlock:
 	spin_unlock_bh(&br->multicast_lock);
 
+	/* A failed addition fails the replay. A deletion cannot be refused and
+	 * is not retried, so deliver as many of them as possible.
+	 */
+	if (err && adding)
+		goto out_free_mdb;
+
 	list_for_each_entry(obj, &mdb_list, list) {
-		err = br_switchdev_mdb_replay_one(nb, dev,
+		ret = br_switchdev_mdb_replay_one(nb, dev,
 						  SWITCHDEV_OBJ_PORT_MDB(obj),
 						  action, ctx, extack);
-		if (err == -EOPNOTSUPP)
-			err = 0;
-		if (err)
-			goto out_free_mdb;
+		if (!ret || ret == -EOPNOTSUPP)
+			continue;
+		if (!err)
+			err = ret;
+		if (adding)
+			break;
 	}
 
 out_free_mdb:

---
base-commit: 9b5851b2827ebc361426082874a1d274aa989799
change-id: 20261227-mdb-del-replay-15b8ccfa2621

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

