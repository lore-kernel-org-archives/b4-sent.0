From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Tue, 15 Dec 2026 04:35:21 +0000
Subject: [PATCH net] net: bridge: switchdev: replay all MDB deletions of a
 leaving port
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-mdb-del-replay-v1-1-70a5b248b604@wizle.tech>
X-B4-Tracking: v=1; b=H4sIAIjDIGsC/yWM0QrCMBAEf6XcswcmkIr+iviQa7b2pI0laUUp/
 XcTfZxhdjfKSIpMl2ajhJdmfcYC5tBQN/h4B2soTPZoW2ON4ykIB4ycMI/+wycn5945CS0MldG
 c0Ov7d3iliIVuf5lXeaBb6lXNxGewJB+7oaoS8uQ10r5/AfFqeX+SAAAA
X-Change-ID: 20261215-mdb-del-replay-75b9f55bd6e1
To: Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Florian Fainelli <f.fainelli@gmail.com>, 
 Vladimir Oltean <vladimir.oltean@nxp.com>
Cc: bridge@lists.linux.dev, netdev@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797309321; l=2141;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=zPgVoQVfPf0PLL7cY3LxbXnNSbqo91VVkWZZdXx+Azc=;
 b=wFZ2YixuJblyopWroLW0oFfPAl4Uz7fRkW+R2/TtmZbqWbgyLtGUEmMLkq5QY1F6+yK2MWr8N
 Y0yKxKX498vBTP+bCEkU7u/bbUAYXDQDaagIpv5CvqYUCpqhAl8PPVt
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a port stops offloading a bridge, br_switchdev_mdb_replay()
replays the deletion of the port's MDB entries and stops at the first
one that fails. The entries after it stay with the driver, and nothing
deletes them later.

A deletion has nothing to roll back, and the caller ignores the result
of the deletion replay. Go on with the other deletions after a failure.

Tested on dsa_loop, given test-only MDB operations whose first deletion
fails, with three permanent groups on a port and the port then leaving
the bridge: before, the driver got one deletion for the port and none
for the host entries of the CPU port; with this, all three for the port
and both for the CPU port.

The change, this message and the test were written with an AI coding
assistant (Claude Opus 5.5), which also ran the test.

Fixes: 7e8c18586daf ("net: bridge: allow the switchdev replay functions to be called for deletion")
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
Split out of "net: bridge, dsa: pair the MDB additions and deletions" v2,
as Nikolay asked in its review:
https://lore.kernel.org/r/f3c31a1f-b250-47a3-94c4-370bbb49277c@blackwall.org

Unlike v2 of that series, the MDB is still not replayed with multicast
snooping disabled; that part goes back to the series.
---
 net/bridge/br_switchdev.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/net/bridge/br_switchdev.c b/net/bridge/br_switchdev.c
index 10f3aea6a1f8..40465d4a800a 100644
--- a/net/bridge/br_switchdev.c
+++ b/net/bridge/br_switchdev.c
@@ -767,7 +767,8 @@ br_switchdev_mdb_replay(struct net_device *br_dev, struct net_device *dev,
 		err = br_switchdev_mdb_replay_one(nb, dev,
 						  SWITCHDEV_OBJ_PORT_MDB(obj),
 						  action, ctx, extack);
-		if (err == -EOPNOTSUPP)
+		/* A deletion has nothing to roll back: go on with the others */
+		if (err == -EOPNOTSUPP || !adding)
 			err = 0;
 		if (err)
 			goto out_free_mdb;

---
base-commit: 548a0565220f0d095aa203f03f0c84dd33f5cebc
change-id: 20261215-mdb-del-replay-75b9f55bd6e1

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

