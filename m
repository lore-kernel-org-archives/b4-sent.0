From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 01 Jan 2027 22:08:14 +0000
Subject: [PATCH net-next v4 3/3] net: dsa: index port MDB entries in an
 rhashtable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-mdb-pair-v4-3-d83b0911ad3f@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798841570; l=14130;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=aCb8JNa25W4ebvQxf6zuMi3WMqMK/k49vT/ZcdlHvyw=;
 b=E3Ven+fHVB4TUeYCFrx+Vm/ZGVrzf7vwKsko2I9lZs9dU7BOE1Rf3dI4WjYWpdS7gqh2iIDuq
 Vlxg7X/jJ9EAEa71uRoJR3gQ7zVUCenj81YTwL8ym/6g6Gu+A9gAD8Y
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

DSA looks up the MDB entries of a port, and the bridge memberships of a
user port, by walking a list. The bridge replays the deletions for a port
that leaves it in the reverse order of the additions, so each of them
walks both lists to the end, under rtnl_lock. An addition walks them to
the end too, as it finds nothing. A bridge can have thousands of groups,
and the time for all of them grows with the square of their number.

Look both up in rhashtables: the entries by MAC address, VID and database,
and the memberships by cookie. Keep the lists for the walks over all
entries, such as the one in dsa_mdb_present_in_other_db(), which looks for
an address in any database. What is counted and when the driver is called
does not change.

The key of an entry includes a struct dsa_db, which cannot be hashed as a
whole: it is a union with padding, and struct dsa_bridge in it has a
refcount that changes from one call to another. Hash and compare only the
members that dsa_db_equal() looks at.

Insert into the tables before calling the driver, as the insertion can
fail.

Time in br_switchdev_mdb_replay() under rtnl_lock in an arm64 virtme-ng
VM (TCG, dsa_loop with no-op port_mdb_add/del ops, median of 3 runs via
function_graph) when a port joins a bridge with N host groups (replay)
and when a port with N port groups leaves it (teardown), with patch 2
only (list) and with this patch (rhashtable):

  groups   replay (list / rht)      teardown (list / rht)
  ------   ----------------------   ----------------------
      16      2.5 ms /   2.4 ms        1.3 ms /   2.4 ms
     256     28.7 ms /  17.1 ms        8.2 ms /  14.7 ms
    1024     63.7 ms /  64.4 ms       39.2 ms /  55.9 ms
    4096    383.7 ms / 236.9 ms      311.7 ms / 200.7 ms
    8192   2230.3 ms / 490.0 ms     1132.5 ms / 395.5 ms

With the hash tables both paths scale linearly with the number of groups,
cutting the RTNL hold time at 8192 groups by 4.6x on replay and 2.9x on
teardown. Under TCG emulation the per-lookup constant of rhashtable makes
it slightly slower below ~1024 entries, where absolute times are still
tens of milliseconds.

Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 include/net/dsa.h |  14 +++++---
 net/dsa/dsa.c     |  20 +++++++++++
 net/dsa/port.c    |  36 ++++++++++++++-----
 net/dsa/port.h    |   1 +
 net/dsa/switch.c  | 103 ++++++++++++++++++++++++++++++++++++++++++++++++++----
 net/dsa/switch.h  |   1 +
 6 files changed, 156 insertions(+), 19 deletions(-)

diff --git a/include/net/dsa.h b/include/net/dsa.h
index 9d9a398c05dd3..31bb9e7721ccd 100644
--- a/include/net/dsa.h
+++ b/include/net/dsa.h
@@ -11,6 +11,7 @@
 #include <linux/if_ether.h>
 #include <linux/list.h>
 #include <linux/notifier.h>
+#include <linux/rhashtable-types.h>
 #include <linux/timer.h>
 #include <linux/workqueue.h>
 #include <linux/of.h>
@@ -327,13 +328,16 @@ struct dsa_port {
 	struct mutex		addr_lists_lock;
 	struct list_head	fdbs;
 	struct list_head	mdbs;
+	/* The entries of @mdbs by address, VID and database */
+	struct rhashtable	mdb_ht;
 
-	/* The bridge MDB memberships that this port has accepted. Each holds
-	 * one reference on @mdbs of this port or, for a host join, of the CPU
-	 * port, and of the DSA links on the way. Valid only on user ports,
-	 * under rtnl_lock.
+	/* The bridge MDB memberships that this port has accepted, and the same
+	 * by cookie. Each holds one reference on @mdbs of this port or, for a
+	 * host join, of the CPU port, and of the DSA links on the way. Valid
+	 * only on user ports, under rtnl_lock.
 	 */
 	struct list_head	bridge_mdbs;
+	struct rhashtable	bridge_mdb_ht;
 
 	struct mutex		vlans_lock;
 	union {
@@ -391,6 +395,8 @@ struct dsa_mac_addr {
 	 */
 	bool installed;
 	struct list_head list;
+	/* Used only on dsa_port::mdbs */
+	struct rhash_head ht_node;
 	struct dsa_db db;
 };
 
diff --git a/net/dsa/dsa.c b/net/dsa/dsa.c
index 09d7104aa3b9d..b099cd03fede6 100644
--- a/net/dsa/dsa.c
+++ b/net/dsa/dsa.c
@@ -13,6 +13,7 @@
 #include <linux/list.h>
 #include <linux/module.h>
 #include <linux/netdevice.h>
+#include <linux/rhashtable.h>
 #include <linux/slab.h>
 #include <linux/rtnetlink.h>
 #include <linux/of.h>
@@ -1097,6 +1098,12 @@ static struct dsa_port *dsa_port_touch(struct dsa_switch *ds, int index)
 	if (!dp)
 		return NULL;
 
+	if (dsa_port_mdb_ht_init(dp))
+		goto err_free_port;
+
+	if (dsa_port_bridge_mdb_ht_init(dp))
+		goto err_destroy_mdb_ht;
+
 	dp->ds = ds;
 	dp->index = index;
 
@@ -1110,6 +1117,12 @@ static struct dsa_port *dsa_port_touch(struct dsa_switch *ds, int index)
 	list_add_tail(&dp->list, &dst->ports);
 
 	return dp;
+
+err_destroy_mdb_ht:
+	rhashtable_destroy(&dp->mdb_ht);
+err_free_port:
+	kfree(dp);
+	return NULL;
 }
 
 static int dsa_port_parse_user(struct dsa_port *dp, const char *name)
@@ -1507,6 +1520,13 @@ static void dsa_switch_release_ports(struct dsa_switch *ds)
 			kfree(a);
 		}
 
+		/* Stops the resizing, which looks at the entries, before they
+		 * are freed
+		 */
+		rhashtable_destroy(&dp->mdb_ht);
+		/* Emptied when the port left its last bridge */
+		rhashtable_destroy(&dp->bridge_mdb_ht);
+
 		list_for_each_entry_safe(a, tmp, &dp->mdbs, list) {
 			dev_info(ds->dev,
 				 "Cleaning up multicast address %pM vid %u from port %d\n",
diff --git a/net/dsa/port.c b/net/dsa/port.c
index f07a049587866..355f540f7f92d 100644
--- a/net/dsa/port.c
+++ b/net/dsa/port.c
@@ -11,6 +11,7 @@
 #include <linux/notifier.h>
 #include <linux/of_mdio.h>
 #include <linux/of_net.h>
+#include <linux/rhashtable.h>
 #include <linux/rtnetlink.h>
 
 #include "dsa.h"
@@ -436,6 +437,7 @@ static void dsa_port_switchdev_unsync_attrs(struct dsa_port *dp,
  * tells which of them holds a reference on it.
  */
 struct dsa_bridge_mdb {
+	struct rhash_head ht_node;
 	struct list_head list;
 	u64 cookie;
 	unsigned char addr[ETH_ALEN];
@@ -443,16 +445,23 @@ struct dsa_bridge_mdb {
 	bool host;
 };
 
+static const struct rhashtable_params dsa_bridge_mdb_rht_params = {
+	.head_offset = offsetof(struct dsa_bridge_mdb, ht_node),
+	.key_offset = offsetof(struct dsa_bridge_mdb, cookie),
+	.key_len = sizeof_field(struct dsa_bridge_mdb, cookie),
+	.automatic_shrinking = true,
+};
+
+int dsa_port_bridge_mdb_ht_init(struct dsa_port *dp)
+{
+	return rhashtable_init(&dp->bridge_mdb_ht, &dsa_bridge_mdb_rht_params);
+}
+
 static struct dsa_bridge_mdb *dsa_port_bridge_mdb_find(struct dsa_port *dp,
 						       u64 cookie)
 {
-	struct dsa_bridge_mdb *entry;
-
-	list_for_each_entry(entry, &dp->bridge_mdbs, list)
-		if (entry->cookie == cookie)
-			return entry;
-
-	return NULL;
+	return rhashtable_lookup_fast(&dp->bridge_mdb_ht, &cookie,
+				      dsa_bridge_mdb_rht_params);
 }
 
 static struct dsa_db dsa_port_bridge_mdb_db(const struct dsa_port *dp)
@@ -509,10 +518,16 @@ static int dsa_port_bridge_mdb_add(struct dsa_port *dp,
 	entry->vid = mdb->vid;
 	entry->host = host;
 
+	/* Can fail, so do it while there is nothing to undo in the drivers */
+	err = rhashtable_insert_fast(&dp->bridge_mdb_ht, &entry->ht_node,
+				     dsa_bridge_mdb_rht_params);
+	if (err)
+		goto err_free;
+
 	if (host) {
 		err = dev_mc_add(conduit, mdb->addr);
 		if (err)
-			goto err_free;
+			goto err_remove;
 	}
 
 	err = dsa_port_notify_robust(dp, e_up, e_down, &info);
@@ -526,6 +541,9 @@ static int dsa_port_bridge_mdb_add(struct dsa_port *dp,
 err_mc_del:
 	if (host)
 		dev_mc_del(conduit, mdb->addr);
+err_remove:
+	rhashtable_remove_fast(&dp->bridge_mdb_ht, &entry->ht_node,
+			       dsa_bridge_mdb_rht_params);
 err_free:
 	kfree(entry);
 	return err;
@@ -558,6 +576,8 @@ static int dsa_port_bridge_mdb_del(struct dsa_port *dp,
 	/* The membership ends here in any case. A port whose driver fails keeps
 	 * the entry without references, see dsa_port_mdb_retry_del().
 	 */
+	rhashtable_remove_fast(&dp->bridge_mdb_ht, &entry->ht_node,
+			       dsa_bridge_mdb_rht_params);
 	list_del(&entry->list);
 	kfree(entry);
 
diff --git a/net/dsa/port.h b/net/dsa/port.h
index f7584b4f62cc3..0baefda6fccc6 100644
--- a/net/dsa/port.h
+++ b/net/dsa/port.h
@@ -63,6 +63,7 @@ int dsa_port_lag_fdb_add(struct dsa_port *dp, const unsigned char *addr,
 int dsa_port_lag_fdb_del(struct dsa_port *dp, const unsigned char *addr,
 			 u16 vid);
 int dsa_port_fdb_dump(struct dsa_port *dp, dsa_fdb_dump_cb_t *cb, void *data);
+int dsa_port_bridge_mdb_ht_init(struct dsa_port *dp);
 int dsa_port_mdb_add(struct dsa_port *dp,
 		     const struct switchdev_obj_port_mdb *mdb);
 int dsa_port_mdb_del(struct dsa_port *dp,
diff --git a/net/dsa/switch.c b/net/dsa/switch.c
index 299bffcd94cc7..d18aa70279992 100644
--- a/net/dsa/switch.c
+++ b/net/dsa/switch.c
@@ -6,10 +6,13 @@
  *	Vivien Didelot <vivien.didelot@savoirfairelinux.com>
  */
 
+#include <linux/hash.h>
 #include <linux/if_bridge.h>
+#include <linux/jhash.h>
 #include <linux/netdevice.h>
 #include <linux/notifier.h>
 #include <linux/if_vlan.h>
+#include <linux/rhashtable.h>
 #include <net/switchdev.h>
 
 #include "dsa.h"
@@ -164,6 +167,78 @@ static struct dsa_mac_addr *dsa_mac_addr_find(struct list_head *addr_list,
 	return NULL;
 }
 
+struct dsa_mdb_key {
+	const unsigned char *addr;
+	u16 vid;
+	const struct dsa_db *db;
+};
+
+/* Hash only what dsa_db_equal() compares: the rest of struct dsa_db, such as
+ * the refcount in struct dsa_bridge, can differ between equal databases.
+ */
+static u32 dsa_mdb_hash(const unsigned char *addr, u16 vid,
+			const struct dsa_db *db, u32 seed)
+{
+	u32 id = 0;
+
+	if (db->type == DSA_DB_PORT)
+		id = hash_ptr(db->dp, 32);
+	else if (db->type == DSA_DB_BRIDGE)
+		id = db->bridge.num;
+
+	return jhash_3words(vid, db->type, id, jhash(addr, ETH_ALEN, seed));
+}
+
+static u32 dsa_mdb_key_hashfn(const void *data, u32 len, u32 seed)
+{
+	const struct dsa_mdb_key *key = data;
+
+	return dsa_mdb_hash(key->addr, key->vid, key->db, seed);
+}
+
+static u32 dsa_mdb_obj_hashfn(const void *data, u32 len, u32 seed)
+{
+	const struct dsa_mac_addr *a = data;
+
+	return dsa_mdb_hash(a->addr, a->vid, &a->db, seed);
+}
+
+static int dsa_mdb_obj_cmpfn(struct rhashtable_compare_arg *arg,
+			     const void *obj)
+{
+	const struct dsa_mdb_key *key = arg->key;
+	const struct dsa_mac_addr *a = obj;
+
+	return !ether_addr_equal(a->addr, key->addr) || a->vid != key->vid ||
+	       !dsa_db_equal(&a->db, key->db);
+}
+
+static const struct rhashtable_params dsa_mdb_rht_params = {
+	.head_offset = offsetof(struct dsa_mac_addr, ht_node),
+	.hashfn = dsa_mdb_key_hashfn,
+	.obj_hashfn = dsa_mdb_obj_hashfn,
+	.obj_cmpfn = dsa_mdb_obj_cmpfn,
+	.automatic_shrinking = true,
+};
+
+int dsa_port_mdb_ht_init(struct dsa_port *dp)
+{
+	return rhashtable_init(&dp->mdb_ht, &dsa_mdb_rht_params);
+}
+
+static struct dsa_mac_addr *
+dsa_port_mdb_find(struct dsa_port *dp, const struct switchdev_obj_port_mdb *mdb,
+		  const struct dsa_db *db)
+{
+	struct dsa_mdb_key key = {
+		.addr = mdb->addr,
+		.vid = mdb->vid,
+		.db = db,
+	};
+
+	return rhashtable_lookup_fast(&dp->mdb_ht, &key, dsa_mdb_rht_params);
+}
+
 /* With @refresh, the caller holds a reference already and does not get another
  * one, but the driver programs the entry again. An error leaves the references
  * as they were.
@@ -179,7 +254,7 @@ static int dsa_port_do_mdb_add(struct dsa_port *dp,
 
 	mutex_lock(&dp->addr_lists_lock);
 
-	a = dsa_mac_addr_find(&dp->mdbs, mdb->addr, mdb->vid, db);
+	a = dsa_port_mdb_find(dp, mdb, &db);
 	if (a) {
 		if (refresh || !a->installed) {
 			err = ds->ops->port_mdb_add(ds, port, mdb, db);
@@ -211,18 +286,29 @@ static int dsa_port_do_mdb_add(struct dsa_port *dp,
 		goto out;
 	}
 
+	ether_addr_copy(a->addr, mdb->addr);
+	a->vid = mdb->vid;
+	a->db = db;
+	refcount_set(&a->refcount, 1);
+	a->installed = true;
+
+	/* Can fail, so do it while there is nothing to undo in the driver */
+	err = rhashtable_insert_fast(&dp->mdb_ht, &a->ht_node,
+				     dsa_mdb_rht_params);
+	if (err) {
+		kfree(a);
+		goto out;
+	}
+
 	err = ds->ops->port_mdb_add(ds, port, mdb, db);
 	trace_dsa_mdb_add_hw(dp, mdb->addr, mdb->vid, &db, err);
 	if (err) {
+		rhashtable_remove_fast(&dp->mdb_ht, &a->ht_node,
+				       dsa_mdb_rht_params);
 		kfree(a);
 		goto out;
 	}
 
-	ether_addr_copy(a->addr, mdb->addr);
-	a->vid = mdb->vid;
-	a->db = db;
-	refcount_set(&a->refcount, 1);
-	a->installed = true;
 	list_add_tail(&a->list, &dp->mdbs);
 
 out:
@@ -246,7 +332,7 @@ static int dsa_port_do_mdb_del(struct dsa_port *dp,
 
 	mutex_lock(&dp->addr_lists_lock);
 
-	a = dsa_mac_addr_find(&dp->mdbs, mdb->addr, mdb->vid, db);
+	a = dsa_port_mdb_find(dp, mdb, &db);
 	if (!a) {
 		trace_dsa_mdb_del_not_found(dp, mdb->addr, mdb->vid, &db);
 		err = -ENOENT;
@@ -268,6 +354,7 @@ static int dsa_port_do_mdb_del(struct dsa_port *dp,
 		goto out;
 	}
 
+	rhashtable_remove_fast(&dp->mdb_ht, &a->ht_node, dsa_mdb_rht_params);
 	list_del(&a->list);
 	kfree(a);
 
@@ -314,6 +401,8 @@ void dsa_port_mdb_retry_del(struct dsa_port *dp, struct dsa_db db, bool forget)
 				"port %d failed to delete %pM vid %d from mdb: %pe\n",
 				port, mdb.addr, mdb.vid, ERR_PTR(err));
 
+		rhashtable_remove_fast(&dp->mdb_ht, &a->ht_node,
+				       dsa_mdb_rht_params);
 		list_del(&a->list);
 		kfree(a);
 	}
diff --git a/net/dsa/switch.h b/net/dsa/switch.h
index 2fe9b0818ddd6..1e2babdd706ff 100644
--- a/net/dsa/switch.h
+++ b/net/dsa/switch.h
@@ -121,6 +121,7 @@ struct dsa_notifier_conduit_state_info {
 struct dsa_vlan *dsa_vlan_find(struct list_head *vlan_list,
 			       const struct switchdev_obj_port_vlan *vlan);
 
+int dsa_port_mdb_ht_init(struct dsa_port *dp);
 void dsa_port_mdb_retry_del(struct dsa_port *dp, struct dsa_db db, bool forget);
 
 int dsa_tree_notify(struct dsa_switch_tree *dst, unsigned long e, void *v);

-- 
2.47.3

