From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Tue, 08 Dec 2026 20:16:10 +0000
Subject: [PATCH net-next 3/4] net: bridge: switchdev: process deferred
 events before deletion replay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mdb-pair-v1-3-eb19e70f21de@wizle.tech>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796760969; l=2311;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=sRDxAuODMf2AY1kn9QSVzDJ3eaRtGVfWX+uQsI344QQ=;
 b=83KTvbyTSpGKZgCWl7Swtp1dKFzU4ARZ6VAY0bdJzlGTX1T5M+3t4OhYhYTmTzMN/R6yHO5rx
 m9PZgh7aD3MB2aNLo/UOmIbNVz8gBid0gW243fuiGpDL5jugedGEMxD
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a port stops offloading the bridge, the bridge replays to it the
deletions of the FDB, MDB and VLAN objects, and only then processes the
deferred switchdev events. An MDB addition still in the queue then
reaches the port after its deletion, and the port keeps the entry. This
can happen when the port leaves a LAG that stays in the bridge; when it
leaves the bridge itself, del_nbp() has processed the queue already.

Process the deferred events before the deletions. The replays do not
queue any themselves.

Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 net/bridge/br_switchdev.c | 21 +++++++++++----------
 1 file changed, 11 insertions(+), 10 deletions(-)

diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index b9f653173..5d40d9386 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -819,21 +819,22 @@ static void nbp_switchdev_unsync_objs(struct net_bridge_port *p,
 	struct net_device *br_dev = p->br->dev;
 	struct net_device *dev = p->dev;
 
+	/* Make sure that the device leaving this bridge has seen all
+	 * relevant events before it is disassociated, and before the
+	 * deletions below, which a pending addition must not follow. In
+	 * the normal case, when the device is directly attached to the
+	 * bridge, this is covered by del_nbp(). If the association was
+	 * indirect however, e.g. via a team or bond, and the device is
+	 * leaving that intermediate device, then the bridge port remains
+	 * in place.
+	 */
+	switchdev_deferred_process();
+
 	br_switchdev_fdb_replay(br_dev, ctx, false, atomic_nb);
 
 	br_switchdev_mdb_replay(br_dev, dev, ctx, false, blocking_nb, NULL);
 
 	br_switchdev_vlan_replay(br_dev, ctx, false, blocking_nb, NULL);
-
-	/* Make sure that the device leaving this bridge has seen all
-	 * relevant events before it is disassociated. In the normal
-	 * case, when the device is directly attached to the bridge,
-	 * this is covered by del_nbp(). If the association was indirect
-	 * however, e.g. via a team or bond, and the device is leaving
-	 * that intermediate device, then the bridge port remains in
-	 * place.
-	 */
-	switchdev_deferred_process();
 }
 
 /* Let the bridge know that this port is offloaded, so that it can assign a

-- 
2.39.5

