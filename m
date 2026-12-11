From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 17:18:23 +0000
Subject: [PATCH net-next v2 3/3] net: dsa: count the MDB entries of user
 ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mdb-pair-v2-3-fff1f724b311@wizle.tech>
References: <20261211-mdb-pair-v2-0-fff1f724b311@wizle.tech>
In-Reply-To: <20261211-mdb-pair-v2-0-fff1f724b311@wizle.tech>
To: netdev@vger.kernel.org
Cc: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Simon Horman <horms@kernel.org>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 Willem de Bruijn <willemb@google.com>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 bridge@lists.linux.dev, linux-doc@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009502; l=9229;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=QQu6BWGvNbvxfXuzsBS9cqzzoDxVPKm7HlTb0teIOh8=;
 b=6JBkH8KWWnNtkqgSjB5Sqr/FfPn7KqUEUodEz6N8v7hsTHx2AH4nwhj8afW9Q70tkVk9g0oYk
 RDk5BnkDhXhBzKA1f0fKkfBejBYBavWRhoG2CI1GJMjAWyOZQ94BF3x
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

IP groups that map to the same MAC address reach a port as additions of
the same MDB entry, one for each group. DSA counts the entries of CPU and
DSA ports, but passes those of user ports straight to the driver, so the
deletion of one group removes the entry from the port while another
group still needs it, and the switch stops forwarding that group there.

Count the entries of user ports too. The bridge notifies switchdev of
each group joined and left, and replays them all when a port joins or
leaves, so the additions and deletions pair up. An entry whose addition
the driver refused is not counted, and its deletion on a user port
returns -EOPNOTSUPP, as it is not offloaded there. An entry the driver
fails to delete from a user port is dropped all the same: the bridge
does not retry the deletion, and the entry kept would hide later
additions from the driver.

For the same reason, a user port leaving a bridge deletes what is left
of its entries there. The deletions the bridge replays do not cover an
addition that the switchdev deferred queue delivers after them, and an
addition replay that failed partway is not undone.

Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 Documentation/networking/dsa/dsa.rst |  4 ++-
 include/net/dsa.h                    |  5 +--
 net/dsa/port.c                       |  1 +
 net/dsa/switch.c                     | 65 ++++++++++++++++++++++++++----------
 net/dsa/switch.h                     |  2 ++
 net/dsa/trace.h                      | 18 +++++-----
 6 files changed, 65 insertions(+), 30 deletions(-)

diff --git a/Documentation/networking/dsa/dsa.rst b/Documentation/networking/dsa/dsa.rst
index 7edfdd555f05..ab3462496da8 100644
--- a/Documentation/networking/dsa/dsa.rst
+++ b/Documentation/networking/dsa/dsa.rst
@@ -1013,7 +1013,9 @@ Bridge VLAN filtering
 - ``port_mdb_add``: bridge layer function invoked when the bridge wants to install
   a multicast database entry. The switch hardware should be programmed with the
   specified address in the specified VLAN ID in the forwarding database
-  associated with this VLAN ID.
+  associated with this VLAN ID. DSA counts the entries of every port, so that
+  IP groups which map to the same address install it once and remove it with
+  the last of them.
 
 - ``port_mdb_del``: bridge layer function invoked when the bridge wants to remove a
   multicast database entry, the switch hardware should be programmed to delete
diff --git a/include/net/dsa.h b/include/net/dsa.h
index 09f3043d57f0..097689b751c7 100644
--- a/include/net/dsa.h
+++ b/include/net/dsa.h
@@ -319,8 +319,9 @@ struct dsa_port {
 	 */
 	const struct ethtool_ops *orig_ethtool_ops;
 
-	/* List of MAC addresses that must be forwarded on this port.
-	 * These are only valid on CPU ports and DSA links.
+	/* MAC addresses that must be forwarded on this port, counted by
+	 * their users: unicast ones on CPU ports and DSA links, multicast
+	 * ones on every port.
 	 */
 	struct mutex		addr_lists_lock;
 	struct list_head	fdbs;
diff --git a/net/dsa/port.c b/net/dsa/port.c
index 54c970984095..75c07fe1069a 100644
--- a/net/dsa/port.c
+++ b/net/dsa/port.c
@@ -463,6 +463,7 @@ static void dsa_port_bridge_destroy(struct dsa_port *dp,
 {
 	struct dsa_bridge *bridge = dp->bridge;
 
+	dsa_port_bridge_mdb_flush(dp);
 	dp->bridge = NULL;
 
 	if (!refcount_dec_and_test(&bridge->refcount))
diff --git a/net/dsa/switch.c b/net/dsa/switch.c
index e9bef66fea31..c8c9e260ea70 100644
--- a/net/dsa/switch.c
+++ b/net/dsa/switch.c
@@ -173,14 +173,9 @@ static int dsa_port_do_mdb_add(struct dsa_port *dp,
 	int port = dp->index;
 	int err = 0;
 
-	/* No need to bother with refcounting for user ports */
-	if (!(dsa_port_is_cpu(dp) || dsa_port_is_dsa(dp))) {
-		err = ds->ops->port_mdb_add(ds, port, mdb, db);
-		trace_dsa_mdb_add_hw(dp, mdb->addr, mdb->vid, &db, err);
-
-		return err;
-	}
-
+	/* Counted on user ports too: IP groups that share a MAC address each
+	 * add it.
+	 */
 	mutex_lock(&dp->addr_lists_lock);
 
 	a = dsa_mac_addr_find(&dp->mdbs, mdb->addr, mdb->vid, db);
@@ -225,20 +220,13 @@ static int dsa_port_do_mdb_del(struct dsa_port *dp,
 	int port = dp->index;
 	int err = 0;
 
-	/* No need to bother with refcounting for user ports */
-	if (!(dsa_port_is_cpu(dp) || dsa_port_is_dsa(dp))) {
-		err = ds->ops->port_mdb_del(ds, port, mdb, db);
-		trace_dsa_mdb_del_hw(dp, mdb->addr, mdb->vid, &db, err);
-
-		return err;
-	}
-
 	mutex_lock(&dp->addr_lists_lock);
 
 	a = dsa_mac_addr_find(&dp->mdbs, mdb->addr, mdb->vid, db);
 	if (!a) {
 		trace_dsa_mdb_del_not_found(dp, mdb->addr, mdb->vid, &db);
-		err = -ENOENT;
+		/* The driver may have refused to offload it to a user port */
+		err = dsa_port_is_user(dp) ? -EOPNOTSUPP : -ENOENT;
 		goto out;
 	}
 
@@ -250,7 +238,10 @@ static int dsa_port_do_mdb_del(struct dsa_port *dp,
 
 	err = ds->ops->port_mdb_del(ds, port, mdb, db);
 	trace_dsa_mdb_del_hw(dp, mdb->addr, mdb->vid, &db, err);
-	if (err) {
+	/* The bridge does not retry a deletion from a user port, and the entry
+	 * kept would hide its later additions from the driver.
+	 */
+	if (err && !dsa_port_is_user(dp)) {
 		refcount_set(&a->refcount, 1);
 		goto out;
 	}
@@ -264,6 +255,44 @@ static int dsa_port_do_mdb_del(struct dsa_port *dp,
 	return err;
 }
 
+/* Delete what is left of the MDB of a user port on its way out of a bridge.
+ * The deletions the bridge replays miss an addition that the switchdev
+ * deferred queue delivers after them, and an addition replay that failed
+ * partway is not undone.
+ */
+void dsa_port_bridge_mdb_flush(struct dsa_port *dp)
+{
+	struct dsa_db db = {
+		.type = DSA_DB_BRIDGE,
+		.bridge = *dp->bridge,
+	};
+	struct dsa_switch *ds = dp->ds;
+	struct dsa_mac_addr *a, *tmp;
+
+	if (!ds->fdb_isolation)
+		db.bridge.num = 0;
+
+	mutex_lock(&dp->addr_lists_lock);
+
+	list_for_each_entry_safe(a, tmp, &dp->mdbs, list) {
+		struct switchdev_obj_port_mdb mdb = {
+			.vid = a->vid,
+		};
+		int err;
+
+		if (!dsa_db_equal(&a->db, &db))
+			continue;
+
+		ether_addr_copy(mdb.addr, a->addr);
+		err = ds->ops->port_mdb_del(ds, dp->index, &mdb, db);
+		trace_dsa_mdb_del_hw(dp, a->addr, a->vid, &db, err);
+		list_del(&a->list);
+		kfree(a);
+	}
+
+	mutex_unlock(&dp->addr_lists_lock);
+}
+
 static int dsa_port_do_fdb_add(struct dsa_port *dp, const unsigned char *addr,
 			       u16 vid, struct dsa_db db)
 {
diff --git a/net/dsa/switch.h b/net/dsa/switch.h
index 5362ee9bfb68..b7ec11cfd00b 100644
--- a/net/dsa/switch.h
+++ b/net/dsa/switch.h
@@ -121,4 +121,6 @@ int dsa_broadcast(unsigned long e, void *v);
 int dsa_switch_register_notifier(struct dsa_switch *ds);
 void dsa_switch_unregister_notifier(struct dsa_switch *ds);
 
+void dsa_port_bridge_mdb_flush(struct dsa_port *dp);
+
 #endif
diff --git a/net/dsa/trace.h b/net/dsa/trace.h
index 83f3e5f78491..9e556ca4cc67 100644
--- a/net/dsa/trace.h
+++ b/net/dsa/trace.h
@@ -53,9 +53,9 @@ DECLARE_EVENT_CLASS(dsa_port_addr_op_hw,
 		  __entry->vid, __entry->db_buf, __entry->err)
 );
 
-/* Add unicast/multicast address to hardware, either on user ports
- * (where no refcounting is kept), or on shared ports when the entry
- * is first seen and its refcount is 1.
+/* Add unicast/multicast address to hardware, either unicast on user ports
+ * (where no refcounting is kept), or when the entry is first seen and its
+ * refcount is 1.
  */
 DEFINE_EVENT(dsa_port_addr_op_hw, dsa_fdb_add_hw,
 	     TP_PROTO(const struct dsa_port *dp, const unsigned char *addr,
@@ -67,8 +67,8 @@ DEFINE_EVENT(dsa_port_addr_op_hw, dsa_mdb_add_hw,
 		      u16 vid, const struct dsa_db *db, int err),
 	     TP_ARGS(dp, addr, vid, db, err));
 
-/* Delete unicast/multicast address from hardware, either on user ports or
- * when the refcount on shared ports reaches 0
+/* Delete unicast/multicast address from hardware, either unicast on user
+ * ports or when the refcount reaches 0
  */
 DEFINE_EVENT(dsa_port_addr_op_hw, dsa_fdb_del_hw,
 	     TP_PROTO(const struct dsa_port *dp, const unsigned char *addr,
@@ -112,7 +112,9 @@ DECLARE_EVENT_CLASS(dsa_port_addr_op_refcount,
 		  __entry->vid, __entry->db_buf, __entry->refcount)
 );
 
-/* Bump the refcount of an existing unicast/multicast address on shared ports */
+/* Bump the refcount of an existing address: unicast on shared ports, or
+ * multicast on any port
+ */
 DEFINE_EVENT(dsa_port_addr_op_refcount, dsa_fdb_add_bump,
 	     TP_PROTO(const struct dsa_port *dp, const unsigned char *addr,
 		      u16 vid, const struct dsa_db *db,
@@ -125,9 +127,7 @@ DEFINE_EVENT(dsa_port_addr_op_refcount, dsa_mdb_add_bump,
 		      const refcount_t *refcount),
 	     TP_ARGS(dp, addr, vid, db, refcount));
 
-/* Drop the refcount of a multicast address that we still keep on
- * shared ports
- */
+/* Drop the refcount of an address that we still keep on the port */
 DEFINE_EVENT(dsa_port_addr_op_refcount, dsa_fdb_del_drop,
 	     TP_PROTO(const struct dsa_port *dp, const unsigned char *addr,
 		      u16 vid, const struct dsa_db *db,

-- 
2.39.5

