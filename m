From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 01 Jan 2027 22:08:12 +0000
Subject: [PATCH net-next v4 1/3] net: switchdev, bridge: add membership
 cookie to MDB objects
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-mdb-pair-v4-1-d83b0911ad3f@wizle.tech>
References: <20270101-mdb-pair-v4-0-d83b0911ad3f@wizle.tech>
In-Reply-To: <20270101-mdb-pair-v4-0-d83b0911ad3f@wizle.tech>
To: Jiri Pirko <jiri@resnulli.us>, Ivan Vecera <ivecera@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: netdev@vger.kernel.org, bridge@lists.linux.dev, 
 linux-doc@vger.kernel.org, Florian Fainelli <f.fainelli@gmail.com>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841570; l=13173;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=0WqF4fAsZknrT9Qc1bm2zZZE385CdqVBSiUCm+rSiEA=;
 b=M7PGPVErSC8nlsjdlrQ9YfASajsGuu7/+CeKhJWzhkAKFI5Wf9eX0lVKib0iY8FIeaQrCKos1
 X6uDEPSb30QARFv4DZEuVBv6Gkm1ztMELWXkKS10R1Q19QilneW9q0M
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MDB object that the bridge passes to switchdev has only a MAC address
and a VID, and many groups can map to one such pair: the IP groups that
share a MAC address, or a (*, G) entry and its (S, G) entries. So nothing
below the bridge can tell whose addition or deletion it is looking at. It
cannot see that a deletion belongs to a group whose addition had failed,
or that an addition repeats an earlier one. The replay for a port that
joins has the same problem: it skips a group when an addition with its
MAC address and VID is in the deferred queue, even one of another group.

Give each port group and each host join a u64 cookie, which it keeps for
as long as it exists, also across a replace, and pass it in the object.
Compare it in switchdev_obj_eq(), so that a queued addition hides only
itself from the replay. Compare it on completion too, so that the result
of an offload does not go to a port group that has replaced the one it
was for.

The cookies are unique across bridges, not only in one. del_nbp() deletes
the port groups after it has unlinked the port, so their deletions can
still be in the deferred queue when the port joins another bridge.

An (S, G) entry inherits host_joined from its (*, G) entry, and switchdev
is not notified of that. But the replay did pass such an entry on, and so
did its deletion through netlink. Leave its host cookie 0, and skip a
host entry without a cookie in both. br_multicast_host_leave() clears the
cookie, so let it send the notification for __br_mdb_del() as well, which
sent its own afterwards.

The host can also leave an L2 group without a notification. When a port
leaves the group, br_multicast_sg_del_exclude_ports(), which is meant for
(S, G) entries, clears host_joined. The next join of the host would get a
new cookie while the old one was never deleted, so whoever counts cookies
would gain a reference each time. A host cookie tells a real join from an
inherited one, so if there is one, leave through br_multicast_host_leave(),
which deletes it. All other places that clear host_joined either go through
that function or only copy the state of a (*, G) entry to its (S, G)
entries, which have no host cookie.

DSA builds an MDB object of its own for the addresses of standalone
ports. Initialize it, so that its cookie is 0. Nothing uses the cookie of
an object yet.

Suggested-by: Nikolay Aleksandrov <razor@blackwall.org>
Link: https://lore.kernel.org/netdev/2adc8805-6dad-4d92-b9ab-6e868768265c@blackwall.org/
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 include/net/switchdev.h   |  6 ++++++
 net/bridge/br_mdb.c       |  3 +--
 net/bridge/br_multicast.c | 30 ++++++++++++++++++++++++++++--
 net/bridge/br_private.h   |  3 +++
 net/bridge/br_switchdev.c | 28 ++++++++++++++++++++--------
 net/dsa/user.c            |  2 +-
 net/switchdev/switchdev.c |  1 +
 7 files changed, 60 insertions(+), 13 deletions(-)

diff --git a/include/net/switchdev.h b/include/net/switchdev.h
index ee500706496b0..edd0bef97c6f4 100644
--- a/include/net/switchdev.h
+++ b/include/net/switchdev.h
@@ -115,6 +115,12 @@ struct switchdev_obj_port_mdb {
 	struct switchdev_obj obj;
 	unsigned char addr[ETH_ALEN];
 	u16 vid;
+	/* Identifies the bridge membership (a port group or a host join) that
+	 * the object stands for, as several can share @addr and @vid. The same
+	 * in all additions and in the deletion of a membership, never reused.
+	 * 0 if the object does not come from the bridge.
+	 */
+	u64 cookie;
 };
 
 #define SWITCHDEV_OBJ_PORT_MDB(OBJ) \
diff --git a/net/bridge/br_mdb.c b/net/bridge/br_mdb.c
index be65976c2f32f..ab50209053419 100644
--- a/net/bridge/br_mdb.c
+++ b/net/bridge/br_mdb.c
@@ -1381,9 +1381,8 @@ static int __br_mdb_del(const struct br_mdb_config *cfg)
 
 	/* host leave */
 	if (entry->ifindex == mp->br->dev->ifindex && mp->host_joined) {
-		br_multicast_host_leave(mp, false);
+		br_multicast_host_leave(mp, true);
 		err = 0;
-		br_mdb_notify(br->dev, mp, NULL, RTM_DELMDB);
 		if (!mp->ports && netif_running(br->dev))
 			mod_timer(&mp->timer, jiffies);
 		goto unlock;
diff --git a/net/bridge/br_multicast.c b/net/bridge/br_multicast.c
index 016ec1dfcedc2..657d453d21090 100644
--- a/net/bridge/br_multicast.c
+++ b/net/bridge/br_multicast.c
@@ -50,6 +50,11 @@ static const struct rhashtable_params br_sg_port_rht_params = {
 	.automatic_shrinking = true,
 };
 
+/* Shared by all bridges: the deletions of a port that has left a bridge can
+ * reach its driver after the port has joined another one.
+ */
+static atomic64_t br_mdb_cookie;
+
 static void br_multicast_start_querier(struct net_bridge_mcast *brmctx,
 				       struct bridge_mcast_own_query *query);
 static void br_ip4_multicast_add_router(struct net_bridge_mcast *brmctx,
@@ -455,9 +460,14 @@ static void br_multicast_sg_del_exclude_ports(struct net_bridge_mdb_entry *sgmp)
 
 	/* currently the host can only have joined the *,G which means
 	 * we treat it as EXCLUDE {}, so for an S,G it's considered a
-	 * STAR_EXCLUDE entry and we can safely leave it
+	 * STAR_EXCLUDE entry and we can safely leave it. L2 groups get here
+	 * as well, and the host can have joined those itself: it has a cookie
+	 * then, and must leave with a notification.
 	 */
-	sgmp->host_joined = false;
+	if (sgmp->host_cookie)
+		br_multicast_host_leave(sgmp, true);
+	else
+		sgmp->host_joined = false;
 
 	for (pp = &sgmp->ports;
 	     (p = mlock_dereference(*pp, sgmp->br)) != NULL;) {
@@ -1439,6 +1449,18 @@ void br_multicast_update_vlan_dst(struct net_bridge_vlan *vlan, bool add)
 	spin_unlock_bh(&port->br->multicast_lock);
 }
 
+/* Identify a new membership to switchdev, 0 stands for none */
+static u64 br_multicast_next_cookie(void)
+{
+	u64 cookie;
+
+	do {
+		cookie = atomic64_inc_return(&br_mdb_cookie);
+	} while (unlikely(!cookie));
+
+	return cookie;
+}
+
 struct net_bridge_port_group *br_multicast_new_port_group(
 			struct net_bridge_port *port,
 			const struct br_ip *group,
@@ -1475,6 +1497,7 @@ struct net_bridge_port_group *br_multicast_new_port_group(
 	p->flags = flags;
 	p->filter_mode = filter_mode;
 	p->rt_protocol = rt_protocol;
+	p->cookie = br_multicast_next_cookie();
 	p->eht_host_tree = RB_ROOT;
 	p->eht_set_tree = RB_ROOT;
 	p->mcast_gc.destroy = br_multicast_destroy_port_group;
@@ -1527,6 +1550,7 @@ void br_multicast_host_join(const struct net_bridge_mcast *brmctx,
 {
 	if (!mp->host_joined) {
 		mp->host_joined = true;
+		mp->host_cookie = br_multicast_next_cookie();
 		if (br_multicast_is_star_g(&mp->addr))
 			br_multicast_star_g_host_state(mp);
 		if (notify)
@@ -1549,6 +1573,8 @@ void br_multicast_host_leave(struct net_bridge_mdb_entry *mp, bool notify)
 		br_multicast_star_g_host_state(mp);
 	if (notify)
 		br_mdb_notify(mp->br->dev, mp, NULL, RTM_DELMDB);
+	/* The deletion above carries the cookie */
+	mp->host_cookie = 0;
 }
 
 static struct net_bridge_port_group *
diff --git a/net/bridge/br_private.h b/net/bridge/br_private.h
index fa4cc9d6c1788..2343e9ac4b495 100644
--- a/net/bridge/br_private.h
+++ b/net/bridge/br_private.h
@@ -384,6 +384,7 @@ struct net_bridge_port_group {
 	unsigned char			filter_mode;
 	unsigned char			grp_query_rexmit_cnt;
 	unsigned char			rt_protocol;
+	u64				cookie;
 
 	struct hlist_head		src_list;
 	unsigned int			src_ents;
@@ -405,6 +406,8 @@ struct net_bridge_mdb_entry {
 	struct net_bridge_port_group __rcu *ports;
 	struct br_ip			addr;
 	bool				host_joined;
+	/* 0 if host_joined is only inherited from the *,G entry */
+	u64				host_cookie;
 
 	struct timer_list		timer;
 	struct hlist_node		mdb_node;
diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index 10f3aea6a1f82..0dc1edc3596cf 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -511,6 +511,7 @@ static int br_switchdev_vlan_replay(struct net_device *br_dev,
 struct br_switchdev_mdb_complete_info {
 	struct net_bridge_port *port;
 	struct br_ip ip;
+	u64 cookie;
 };
 
 static void br_switchdev_mdb_complete(struct net_device *dev, int err, void *priv)
@@ -532,7 +533,7 @@ static void br_switchdev_mdb_complete(struct net_device *dev, int err, void *pri
 		goto out;
 	for (pp = &mp->ports; (p = mlock_dereference(*pp, br)) != NULL;
 	     pp = &p->next) {
-		if (p->key.port != port)
+		if (p->key.port != port || p->cookie != data->cookie)
 			continue;
 
 		old_flags = p->flags;
@@ -546,8 +547,10 @@ static void br_switchdev_mdb_complete(struct net_device *dev, int err, void *pri
 	kfree(priv);
 }
 
+/* @pg is NULL for a host join */
 static void br_switchdev_mdb_populate(struct switchdev_obj_port_mdb *mdb,
-				      const struct net_bridge_mdb_entry *mp)
+				      const struct net_bridge_mdb_entry *mp,
+				      const struct net_bridge_port_group *pg)
 {
 	if (mp->addr.proto == htons(ETH_P_IP))
 		ip_eth_mc_map(mp->addr.dst.ip4, mdb->addr);
@@ -559,6 +562,7 @@ static void br_switchdev_mdb_populate(struct switchdev_obj_port_mdb *mdb,
 		ether_addr_copy(mdb->addr, mp->addr.dst.mac_addr);
 
 	mdb->vid = mp->addr.vid;
+	mdb->cookie = pg ? pg->cookie : mp->host_cookie;
 }
 
 static void br_switchdev_host_mdb_one(struct net_device *dev,
@@ -574,7 +578,7 @@ static void br_switchdev_host_mdb_one(struct net_device *dev,
 		},
 	};
 
-	br_switchdev_mdb_populate(&mdb, mp);
+	br_switchdev_mdb_populate(&mdb, mp, NULL);
 
 	switch (type) {
 	case RTM_NEWMDB:
@@ -592,6 +596,12 @@ static void br_switchdev_host_mdb(struct net_device *dev,
 	struct net_device *lower_dev;
 	struct list_head *iter;
 
+	/* An S,G entry inherits host_joined from the *,G one, which is the
+	 * only one the host joined and switchdev was notified of.
+	 */
+	if (!mp->host_cookie)
+		return;
+
 	netdev_for_each_lower_dev(dev, lower_dev, iter)
 		br_switchdev_host_mdb_one(dev, lower_dev, mp, type);
 }
@@ -621,6 +631,7 @@ static int br_switchdev_mdb_queue_one(struct list_head *mdb_list,
 				      unsigned long action,
 				      enum switchdev_obj_id id,
 				      const struct net_bridge_mdb_entry *mp,
+				      const struct net_bridge_port_group *pg,
 				      struct net_device *orig_dev)
 {
 	struct switchdev_obj_port_mdb mdb = {
@@ -631,7 +642,7 @@ static int br_switchdev_mdb_queue_one(struct list_head *mdb_list,
 	};
 	struct switchdev_obj_port_mdb *pmdb;
 
-	br_switchdev_mdb_populate(&mdb, mp);
+	br_switchdev_mdb_populate(&mdb, mp, pg);
 
 	if (action == SWITCHDEV_PORT_OBJ_ADD &&
 	    switchdev_port_obj_act_is_deferred(dev, action, &mdb.obj)) {
@@ -670,7 +681,7 @@ void br_switchdev_mdb_notify(struct net_device *dev,
 	if (!pg)
 		return br_switchdev_host_mdb(dev, mp, type);
 
-	br_switchdev_mdb_populate(&mdb, mp);
+	br_switchdev_mdb_populate(&mdb, mp, pg);
 
 	mdb.obj.orig_dev = pg->key.port->dev;
 	switch (type) {
@@ -680,6 +691,7 @@ void br_switchdev_mdb_notify(struct net_device *dev,
 			break;
 		complete_info->port = pg->key.port;
 		complete_info->ip = mp->addr;
+		complete_info->cookie = pg->cookie;
 		mdb.obj.complete_priv = complete_info;
 		mdb.obj.complete = br_switchdev_mdb_complete;
 		if (switchdev_port_obj_add(pg->key.port->dev, &mdb.obj, NULL))
@@ -736,10 +748,10 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 		struct net_bridge_port_group __rcu * const *pp;
 		const struct net_bridge_port_group *p;
 
-		if (mp->host_joined) {
+		if (mp->host_joined && mp->host_cookie) {
 			err = br_switchdev_mdb_queue_one(&mdb_list, dev, action,
 							 SWITCHDEV_OBJ_ID_HOST_MDB,
-							 mp, br_dev);
+							 mp, NULL, br_dev);
 			if (err) {
 				spin_unlock_bh(&br->multicast_lock);
 				goto out_free_mdb;
@@ -753,7 +765,7 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 
 			err = br_switchdev_mdb_queue_one(&mdb_list, dev, action,
 							 SWITCHDEV_OBJ_ID_PORT_MDB,
-							 mp, dev);
+							 mp, p, dev);
 			if (err) {
 				spin_unlock_bh(&br->multicast_lock);
 				goto out_free_mdb;
diff --git a/net/dsa/user.c b/net/dsa/user.c
index d4c855271e9ca..b69efe8a0f7bf 100644
--- a/net/dsa/user.c
+++ b/net/dsa/user.c
@@ -87,7 +87,7 @@ static void dsa_user_standalone_event_work(struct work_struct *work)
 	const unsigned char *addr = standalone_work->addr;
 	struct net_device *dev = standalone_work->dev;
 	struct dsa_port *dp = dsa_user_to_port(dev);
-	struct switchdev_obj_port_mdb mdb;
+	struct switchdev_obj_port_mdb mdb = {};
 	struct dsa_switch *ds = dp->ds;
 	u16 vid = standalone_work->vid;
 	int err;
diff --git a/net/switchdev/switchdev.c b/net/switchdev/switchdev.c
index fbfb25cdfa806..971613e0cd8ef 100644
--- a/net/switchdev/switchdev.c
+++ b/net/switchdev/switchdev.c
@@ -40,6 +40,7 @@ static bool switchdev_obj_eq(const struct switchdev_obj *a,
 		ma = SWITCHDEV_OBJ_PORT_MDB(a);
 		mb = SWITCHDEV_OBJ_PORT_MDB(b);
 		return ma->vid == mb->vid &&
+			ma->cookie == mb->cookie &&
 			ether_addr_equal(ma->addr, mb->addr);
 	default:
 		break;

-- 
2.47.3

