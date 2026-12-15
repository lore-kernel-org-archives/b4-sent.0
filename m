From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Tue, 15 Dec 2026 04:35:01 +0000
Subject: [PATCH net] net: bridge: switchdev: remove an FDB entry the user
 makes dynamic
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-br-fdb-dynamic-v1-1-ef29044e513f@wizle.tech>
X-B4-Tracking: v=1; b=H4sIAHTDIGsC/yWMQQ6CMBBFr0Jm7SS0RYxexbiYtoOMCaNp0UgId
 6fV5Xv5/62QOQlnuDQrJP5IlqcWMIcGwkh6Z5RYGGxre2PNEX3CIXqMi9IkAduT66Nz3bljgnJ
 6JR7k+wteQXmG21/mt39wmGuqzjxlLinSMFZVhjiRKGzbDj0sr2GSAAAA
X-Change-ID: 20261215-br-fdb-dynamic-0736d33494ea
To: Nikolay Aleksandrov <razor@blackwall.org>, 
 Ido Schimmel <idosch@nvidia.com>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Jesse Brandeburg <jbrandeb@kernel.org>, 
 Vladimir Oltean <vladimir.oltean@nxp.com>
Cc: bridge@lists.linux.dev, netdev@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797309300; l=3043;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=UHGxzdJTM3JkLoquDgzOfEq3FxlPAjN6NV6oK9aMCDY=;
 b=B32+cu66f9aQzEL8yCBpGN4I3NvuxNllt/NQuupFt5/MgKflZUoCsvAUrqRS89IzOjYEMqKdB
 prIs4PYWdG6CcaZqO5/Cz76qvU8T35P4WFY1/6c7P0KT6fgU9F8Cnlj
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 927cdea5d209 ("net: bridge: switchdev: don't notify FDB
entries with "master dynamic""), switchdev is not notified of an FDB
entry that the user added as dynamic. The user can also turn an entry
that switchdev holds into such an entry:

  bridge fdb replace $mac dev $port vlan $vid master static
  bridge fdb replace $mac dev $port vlan $vid master dynamic

The second command clears BR_FDB_STATIC, and from then on switchdev is
told neither of the change nor of the deletion of the entry when it ages
out. The driver keeps the static entry it was given, and the bridge
keeps reporting the entry as offloaded. On a locked port, the switch
keeps forwarding frames from that address after the bridge has
forgotten it.

Notify switchdev of the deletion before an existing entry becomes a
dynamic entry added by the user, as br_fdb_update() does before an
entry moves to another port, and clear its offloaded flag.

Tested on 6.18 with an RTL9301 switch and the out-of-tree realtek DSA
driver of OpenWrt: after the replace with "master dynamic", the switch
no longer holds the address, and the bridge entry is not reported as
offloaded. Not tested on other switchdev drivers.

The cause was traced, and the change and this message were written,
with an AI coding assistant (Claude Opus 5.5), which also ran the test
above.

Fixes: 927cdea5d209 ("net: bridge: switchdev: don't notify FDB entries with "master dynamic"")
Link: https://github.com/openwrt/openwrt/pull/27135#discussion_r4816632623
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
A copy of this patch sent on 2026-12-06 went out through a mail relay that
kernel.org refuses, so it never reached the lists; some of you may have
received it directly. It is unchanged apart from being rebased.
---
 net/bridge/br_fdb.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/net/bridge/br_fdb.c b/net/bridge/br_fdb.c
index b601245ad923..d73478c6942d 100644
--- a/net/bridge/br_fdb.c
+++ b/net/bridge/br_fdb.c
@@ -1262,8 +1262,19 @@ static int fdb_add_entry(struct net_bridge *br, struct net_bridge_dst dst,
 		if (flags & NLM_F_EXCL)
 			return -EEXIST;
 
+		/* Switchdev is not notified of a dynamic entry added by the
+		 * user, so remove what it holds before the entry becomes one.
+		 */
+		if (!(state & (NUD_PERMANENT | NUD_NOARP)) &&
+		    !test_bit(BR_FDB_ADDED_BY_EXT_LEARN, &fdb->flags)) {
+			br_switchdev_fdb_notify(br, fdb, RTM_DELNEIGH);
+			if (test_and_clear_bit(BR_FDB_OFFLOADED, &fdb->flags))
+				modified = true;
+		}
+
 		old_dst = br_fdb_dst_read(fdb);
-		modified = fdb_update_dst(fdb, old_dst, dst);
+		if (fdb_update_dst(fdb, old_dst, dst))
+			modified = true;
 
 		set_bit(BR_FDB_ADDED_BY_USER, &fdb->flags);
 		if (test_and_clear_bit(BR_FDB_DYNAMIC_LEARNED, &fdb->flags))

---
base-commit: 548a0565220f0d095aa203f03f0c84dd33f5cebc
change-id: 20261215-br-fdb-dynamic-0736d33494ea

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

