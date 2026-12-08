From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Tue, 08 Dec 2026 20:16:11 +0000
Subject: [PATCH net-next 4/4] net: dsa: count the MDB entries of user ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mdb-pair-v1-4-eb19e70f21de@wizle.tech>
References: <20261208-mdb-pair-v1-0-eb19e70f21de@wizle.tech>
In-Reply-To: <20261208-mdb-pair-v1-0-eb19e70f21de@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796760969; l=3875;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=NcaKYvBFxU+lFiH3fjD0jNSI3RiaTe1ALNRiLrg8fkM=;
 b=lek4GAUCKkXH1byNJEZo1ZKzi/bDpKC2uURBMTkXGlhR/yxvlyJcjr95rJgAmo+PVOHMrW91H
 LwuBT/wECzRAdv/Ey4Jf+YrvMipbB/+G/Ko6pJa/nrk0I3ARz8ia0Vz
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

Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 Documentation/networking/dsa/dsa.rst |  4 +++-
 net/dsa/switch.c                     | 27 +++++++++------------------
 2 files changed, 12 insertions(+), 19 deletions(-)

diff --git a/Documentation/networking/dsa/dsa.rst b/Documentation/networking/dsa/dsa.rst
index 7edfdd555..ab3462496 100644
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
diff --git a/net/dsa/switch.c b/net/dsa/switch.c
index e9bef66fe..5e06150c6 100644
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

-- 
2.39.5

