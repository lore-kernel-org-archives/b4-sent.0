From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Fri, 11 Dec 2026 17:18:22 +0000
Subject: [PATCH net-next v2 2/3] net: bridge: switchdev: replay the whole
 MDB of a port
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mdb-pair-v2-2-fff1f724b311@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797009502; l=1643;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=w11uDYMF8olUsdhG87ErvbteFy+/9kb5De1dqktaktQ=;
 b=1nCTu+drST8RJtI6NkGPzTEczoT17cOYefJMfIbgH1gp2Tv7JGhYQTucRiAqB4vxyNHaHco4u
 HRDFbKuiQJyC4eZVw0/VB+8GLaLIHlA/2yVIv4d5vrasEU4glHLFJZD
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The replay of the MDB of a port that starts or stops offloading the
bridge does not run while multicast snooping is disabled, and the replay
of the deletions stops at the first one that fails. Disabling snooping
deletes the port groups that are not permanent, but leaves the permanent
ones and the host joins in switchdev, and a host leave later reaches all
ports of the bridge. So a port that joins with snooping disabled misses
additions, and a port that leaves keeps entries that its driver was
given.

Replay the MDB also with snooping disabled. There is nothing to roll
back on a deletion, so go on past the ones that fail.

Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/bridge/br_switchdev.c | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)

diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index 908f11c98a36..b9f653173a02 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -715,9 +715,6 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 
 	br = netdev_priv(br_dev);
 
-	if (!br_opt_get(br, BROPT_MULTICAST_ENABLED))
-		return 0;
-
 	if (adding)
 		action = SWITCHDEV_PORT_OBJ_ADD;
 	else
@@ -767,7 +764,8 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 		err = br_switchdev_mdb_replay_one(nb, dev,
 						  SWITCHDEV_OBJ_PORT_MDB(obj),
 						  action, ctx, extack);
-		if (err == -EOPNOTSUPP)
+		/* A deletion has nothing to roll back, so go on with the others */
+		if (err == -EOPNOTSUPP || !adding)
 			err = 0;
 		if (err)
 			goto out_free_mdb;

-- 
2.39.5

