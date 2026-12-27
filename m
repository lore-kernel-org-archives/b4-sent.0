From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Sun, 27 Dec 2026 10:12:22 +0000
Subject: [PATCH net-next v3 2/4] net: bridge: mdb: notify switchdev only on
 membership changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261227-mdb-pair-v3-2-689979a9b9e6@wizle.tech>
References: <20261227-mdb-pair-v3-0-689979a9b9e6@wizle.tech>
In-Reply-To: <20261227-mdb-pair-v3-0-689979a9b9e6@wizle.tech>
To: Jiri Pirko <jiri@resnulli.us>, Ivan Vecera <ivecera@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Ido Schimmel <idosch@nvidia.com>, 
 Andrew Lunn <andrew@lunn.ch>, Vladimir Oltean <olteanv@gmail.com>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, netdev@vger.kernel.org
Cc: netdev@vger.kernel.org, bridge@lists.linux.dev, 
 linux-doc@vger.kernel.org, Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, Vladimir Oltean <olteanv@gmail.com>, 
 Andrew Lunn <andrew@lunn.ch>, 
 =?utf-8?q?Jens_Emil_Schulz_=C3=98stergaard?= <jensemil.schulzostergaard@microchip.com>, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798366349; l=4990;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=uH8lCPck4cd9pHVlvxZEKPD6T+baQwgQE/JH1CRZzC0=;
 b=Wk+qtunHLQJUYaqfIKLb5CZlRxCfxA3i4jk9oPnU4vGpa+FZhXwppC+1GMILVo3kRo2tZd+Z2
 9k/OXGQv3eGByxE2kdxyZ5pIaIGDA80jeqM/8xWcnTYlMEcNV3SmDJg
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The bridge notifies switchdev of a port group not only when it is created,
but also when its state changes: when an IGMPv3 or MLDv2 report changes
its sources or filter mode, when its group timer turns it to INCLUDE and
when its (S, G) entry is blocked or unblocked. The MDB object carries
nothing of that state, so each of these reaches the driver as one more
addition of the same MAC address and VID, while the deletion comes once.

DSA counts the additions on its CPU ports and DSA links, so an entry of a
DSA link that was added more often than deleted stays there for good.

Send these changes to user space alone, as is already done for the
offload flags, and rename br_mdb_flag_change_notify(), which now serves
more than the flags.

A replace through netlink still notifies switchdev. It clears the offload
flags of the port group, and the repeated addition retries an offload
that had failed, which mlxsw relies on. The repeated addition has the
cookie of the first one, so it can be told from a new membership.

Suggested-by: Jens Emil Schulz Østergaard <jensemil.schulzostergaard@microchip.com>
Link: https://lore.kernel.org/netdev/DN4BH0TO8KZ0.1PCZKO375ZQNV@microchip.com/
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/bridge/br_mdb.c       | 9 ++++++---
 net/bridge/br_multicast.c | 8 ++++----
 net/bridge/br_private.h   | 4 ++--
 net/bridge/br_switchdev.c | 2 +-
 4 files changed, 13 insertions(+), 10 deletions(-)

diff --git a/net/bridge/br_mdb.c b/net/bridge/br_mdb.c
index ab5020905..1c57b45b6 100644
--- a/net/bridge/br_mdb.c
+++ b/net/bridge/br_mdb.c
@@ -555,9 +555,12 @@ void br_mdb_notify(struct net_device *dev,
 	__br_mdb_notify(dev, mp, pg, type, true);
 }
 
-void br_mdb_flag_change_notify(struct net_device *dev,
-			       struct net_bridge_mdb_entry *mp,
-			       struct net_bridge_port_group *pg)
+/* For a change of an entry that switchdev already knows: its MDB object only
+ * says that the host or a port is in the group, so tell user space alone.
+ */
+void br_mdb_change_notify(struct net_device *dev,
+			  struct net_bridge_mdb_entry *mp,
+			  struct net_bridge_port_group *pg)
 {
 	__br_mdb_notify(dev, mp, pg, RTM_NEWMDB, false);
 }
diff --git a/net/bridge/br_multicast.c b/net/bridge/br_multicast.c
index d2f1a7dbe..4a6317cdd 100644
--- a/net/bridge/br_multicast.c
+++ b/net/bridge/br_multicast.c
@@ -625,7 +625,7 @@ static void br_multicast_fwd_src_handle(struct net_bridge_group_src *src)
 		sg_mp = br_mdb_ip_get(src->br, &sg_key.addr);
 		if (!sg_mp)
 			return;
-		br_mdb_notify(src->br->dev, sg_mp, sg, RTM_NEWMDB);
+		br_mdb_change_notify(src->br->dev, sg_mp, sg);
 	}
 }
 
@@ -922,7 +922,7 @@ static void br_multicast_port_group_expired(struct timer_list *t)
 
 		if (WARN_ON(!mp))
 			goto out;
-		br_mdb_notify(br->dev, mp, pg, RTM_NEWMDB);
+		br_mdb_change_notify(br->dev, mp, pg);
 	}
 out:
 	spin_unlock(&br->multicast_lock);
@@ -3097,7 +3097,7 @@ static int br_ip4_multicast_igmp3_report(struct net_bridge_mcast *brmctx,
 			break;
 		}
 		if (changed)
-			br_mdb_notify(brmctx->br->dev, mdst, pg, RTM_NEWMDB);
+			br_mdb_change_notify(brmctx->br->dev, mdst, pg);
 unlock_continue:
 		spin_unlock(&brmctx->br->multicast_lock);
 	}
@@ -3239,7 +3239,7 @@ static int br_ip6_multicast_mld2_report(struct net_bridge_mcast *brmctx,
 			break;
 		}
 		if (changed)
-			br_mdb_notify(brmctx->br->dev, mdst, pg, RTM_NEWMDB);
+			br_mdb_change_notify(brmctx->br->dev, mdst, pg);
 unlock_continue:
 		spin_unlock(&brmctx->br->multicast_lock);
 	}
diff --git a/net/bridge/br_private.h b/net/bridge/br_private.h
index 2343e9ac4..36ab5041b 100644
--- a/net/bridge/br_private.h
+++ b/net/bridge/br_private.h
@@ -1165,8 +1165,8 @@ int br_mdb_hash_init(struct net_bridge *br);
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
index 0dc1edc35..686ec4a6e 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -539,7 +539,7 @@ static void br_switchdev_mdb_complete(struct net_device *dev, int err, void *pri
 		old_flags = p->flags;
 		br_multicast_set_pg_offload_flags(p, !err);
 		if (br_mdb_should_notify(br, old_flags ^ p->flags))
-			br_mdb_flag_change_notify(br->dev, mp, p);
+			br_mdb_change_notify(br->dev, mp, p);
 	}
 out:
 	spin_unlock_bh(&br->multicast_lock);

-- 
2.47.3

