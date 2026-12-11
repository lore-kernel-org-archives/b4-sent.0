From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 17:18:21 +0000
Subject: [PATCH net-next v2 1/3] net: bridge: mdb: notify switchdev only
 when a group is joined or left
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-mdb-pair-v2-1-fff1f724b311@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009502; l=7795;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=nNqGwaov/mhOCUoavWMOqsh45wUF4RhC8IDchTMUBAI=;
 b=PtV/A3HUalqeRockm4Wps0EGGoZUq/I7I+fNcFu4Rkvht2ujIGQsjUEOQCPaG9yzVAauPOc8r
 mdeVRkxsWZNA7JN5lC7LO+8dqMD5DmQ+JRlElb1EVeDEdXrqmyk8g/E
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The bridge notifies switchdev of a port group not only when it is created,
but also when it changes: on a replace, when an IGMPv3 or MLDv2 report
changes its sources or filter mode, when its group timer turns it to
INCLUDE and when its (S, G) entry is blocked or unblocked. A host join
that is replaced through netlink is notified again too. Each of these
reaches the driver as one more addition of the same MAC address and VID,
while the deletion comes once.

So the additions and the deletions do not pair up, and nothing can count
them. DSA counts the MDB entries of CPU and DSA ports, and an entry added
more often than deleted stays there for good. A driver whose multicast
entries are keyed by MAC address and VID cannot count either, and when
two IP groups share a MAC address on a port, the deletion of one of them
removes the port from the entry the other still needs.

The MDB object has only the MAC address and the VID, so the changes do
not concern switchdev. Notify it only when the host or a port joins or
leaves a group, and send the changes to user space alone, as is already
done for the offload flags. A replace does not add the entry again, so
keep the offload flags it had: user space gets them with the replace, and
an entry whose offload failed stays so until it is added anew.

Suggested-by: Jens Emil Schulz Østergaard <jensemil.schulzostergaard@microchip.com>
Link: https://lore.kernel.org/netdev/DN4BH0TO8KZ0.1PCZKO375ZQNV@microchip.com/
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/bridge/br_mdb.c       | 35 ++++++++++++++++++++++++++---------
 net/bridge/br_multicast.c |  8 ++++----
 net/bridge/br_private.h   |  4 ++--
 net/bridge/br_switchdev.c |  2 +-
 4 files changed, 33 insertions(+), 16 deletions(-)

diff --git a/net/bridge/br_mdb.c b/net/bridge/br_mdb.c
index be65976c2f32..783551842abe 100644
--- a/net/bridge/br_mdb.c
+++ b/net/bridge/br_mdb.c
@@ -555,9 +555,13 @@ void br_mdb_notify(struct net_device *dev,
 	__br_mdb_notify(dev, mp, pg, type, true);
 }
 
-void br_mdb_flag_change_notify(struct net_device *dev,
-			       struct net_bridge_mdb_entry *mp,
-			       struct net_bridge_port_group *pg)
+/* Switchdev learns only that the host or a port joins or leaves a group, so
+ * that its additions and deletions pair up: its MDB object has the MAC address
+ * and the VID only. Other changes of an entry go to user space alone.
+ */
+void br_mdb_change_notify(struct net_device *dev,
+			  struct net_bridge_mdb_entry *mp,
+			  struct net_bridge_port_group *pg)
 {
 	__br_mdb_notify(dev, mp, pg, RTM_NEWMDB, false);
 }
@@ -736,6 +740,14 @@ __br_mdb_choose_context(struct net_bridge *br,
 	return brmctx;
 }
 
+/* Switchdev is not told of a replace, so the result of its offload stands */
+static void br_mdb_replace_pg_flags(struct net_bridge_port_group *pg,
+				    unsigned char flags)
+{
+	pg->flags = flags | (pg->flags & (MDB_PG_FLAGS_OFFLOAD |
+					  MDB_PG_FLAGS_OFFLOAD_FAILED));
+}
+
 static int br_mdb_replace_group_sg(const struct br_mdb_config *cfg,
 				   struct net_bridge_mdb_entry *mp,
 				   struct net_bridge_port_group *pg,
@@ -744,7 +756,7 @@ static int br_mdb_replace_group_sg(const struct br_mdb_config *cfg,
 {
 	unsigned long now = jiffies;
 
-	pg->flags = flags;
+	br_mdb_replace_pg_flags(pg, flags);
 	pg->rt_protocol = cfg->rt_protocol;
 	if (!(flags & MDB_PG_FLAGS_PERMANENT) && !cfg->src_entry)
 		mod_timer(&pg->timer,
@@ -752,7 +764,7 @@ static int br_mdb_replace_group_sg(const struct br_mdb_config *cfg,
 	else
 		timer_delete(&pg->timer);
 
-	br_mdb_notify(cfg->br->dev, mp, pg, RTM_NEWMDB);
+	br_mdb_change_notify(cfg->br->dev, mp, pg);
 
 	return 0;
 }
@@ -967,7 +979,7 @@ static int br_mdb_replace_group_star_g(const struct br_mdb_config *cfg,
 	if (err)
 		return err;
 
-	pg->flags = flags;
+	br_mdb_replace_pg_flags(pg, flags);
 	pg->filter_mode = cfg->filter_mode;
 	pg->rt_protocol = cfg->rt_protocol;
 	if (!(flags & MDB_PG_FLAGS_PERMANENT) &&
@@ -977,7 +989,7 @@ static int br_mdb_replace_group_star_g(const struct br_mdb_config *cfg,
 	else
 		timer_delete(&pg->timer);
 
-	br_mdb_notify(cfg->br->dev, mp, pg, RTM_NEWMDB);
+	br_mdb_change_notify(cfg->br->dev, mp, pg);
 
 	if (br_multicast_should_handle_mode(brmctx, cfg->group.proto))
 		br_multicast_star_g_handle_mode(pg, cfg->filter_mode);
@@ -1063,13 +1075,18 @@ static int br_mdb_add_group(const struct br_mdb_config *cfg,
 
 	/* host join */
 	if (!port) {
-		if (mp->host_joined && !(cfg->nlflags & NLM_F_REPLACE)) {
+		bool joined = mp->host_joined;
+
+		if (joined && !(cfg->nlflags & NLM_F_REPLACE)) {
 			NL_SET_ERR_MSG_MOD(extack, "Group is already joined by host");
 			return -EEXIST;
 		}
 
 		br_multicast_host_join(brmctx, mp, false);
-		br_mdb_notify(br->dev, mp, NULL, RTM_NEWMDB);
+		if (joined)
+			br_mdb_change_notify(br->dev, mp, NULL);
+		else
+			br_mdb_notify(br->dev, mp, NULL, RTM_NEWMDB);
 
 		return 0;
 	}
diff --git a/net/bridge/br_multicast.c b/net/bridge/br_multicast.c
index 907918b31251..c1f08993199a 100644
--- a/net/bridge/br_multicast.c
+++ b/net/bridge/br_multicast.c
@@ -620,7 +620,7 @@ static void br_multicast_fwd_src_handle(struct net_bridge_group_src *src)
 		sg_mp = br_mdb_ip_get(src->br, &sg_key.addr);
 		if (!sg_mp)
 			return;
-		br_mdb_notify(src->br->dev, sg_mp, sg, RTM_NEWMDB);
+		br_mdb_change_notify(src->br->dev, sg_mp, sg);
 	}
 }
 
@@ -917,7 +917,7 @@ static void br_multicast_port_group_expired(struct timer_list *t)
 
 		if (WARN_ON(!mp))
 			goto out;
-		br_mdb_notify(br->dev, mp, pg, RTM_NEWMDB);
+		br_mdb_change_notify(br->dev, mp, pg);
 	}
 out:
 	spin_unlock(&br->multicast_lock);
@@ -3076,7 +3076,7 @@ static int br_ip4_multicast_igmp3_report(struct net_bridge_mcast *brmctx,
 			break;
 		}
 		if (changed)
-			br_mdb_notify(brmctx->br->dev, mdst, pg, RTM_NEWMDB);
+			br_mdb_change_notify(brmctx->br->dev, mdst, pg);
 unlock_continue:
 		spin_unlock(&brmctx->br->multicast_lock);
 	}
@@ -3218,7 +3218,7 @@ static int br_ip6_multicast_mld2_report(struct net_bridge_mcast *brmctx,
 			break;
 		}
 		if (changed)
-			br_mdb_notify(brmctx->br->dev, mdst, pg, RTM_NEWMDB);
+			br_mdb_change_notify(brmctx->br->dev, mdst, pg);
 unlock_continue:
 		spin_unlock(&brmctx->br->multicast_lock);
 	}
diff --git a/net/bridge/br_private.h b/net/bridge/br_private.h
index 7b12ba946d44..75a2f7bb65bd 100644
--- a/net/bridge/br_private.h
+++ b/net/bridge/br_private.h
@@ -1162,8 +1162,8 @@ int br_mdb_hash_init(struct net_bridge *br);
 void br_mdb_hash_fini(struct net_bridge *br);
 void br_mdb_notify(struct net_device *dev, struct net_bridge_mdb_entry *mp,
 		   struct net_bridge_port_group *pg, int type);
-void br_mdb_flag_change_notify(struct net_device *dev, struct net_bridge_mdb_entry *mp,
-			       struct net_bridge_port_group *pg);
+void br_mdb_change_notify(struct net_device *dev, struct net_bridge_mdb_entry *mp,
+			  struct net_bridge_port_group *pg);
 void br_rtr_notify(struct net_device *dev, struct net_bridge_mcast_port *pmctx,
 		   int type);
 void br_multicast_del_pg(struct net_bridge_mdb_entry *mp,
diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index 10f3aea6a1f8..908f11c98a36 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -538,7 +538,7 @@ static void br_switchdev_mdb_complete(struct net_device *dev, int err, void *pri
 		old_flags = p->flags;
 		br_multicast_set_pg_offload_flags(p, !err);
 		if (br_mdb_should_notify(br, old_flags ^ p->flags))
-			br_mdb_flag_change_notify(br->dev, mp, p);
+			br_mdb_change_notify(br->dev, mp, p);
 	}
 out:
 	spin_unlock_bh(&br->multicast_lock);

-- 
2.39.5

