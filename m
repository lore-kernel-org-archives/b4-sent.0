From: Yu Gao <SuperSkidder@qq.com>
Date: Wed, 02 Dec 2026 01:18:17 +0800
Subject: [PATCH net v3 2/3] net: lapbether: bound the receive queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-lapb-unlock-v3-v3-2-65b6ce65141b@qq.com>
References: <20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com>
In-Reply-To: <20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com>
To: Martin Schiller <ms@dev.tdt.de>, netdev@vger.kernel.org
Cc: Hillf Danton <hdanton@sina.com>, 
 "David S. Miller" <davem@davemloft.net>, Simon Horman <horms@kernel.org>, 
 Xie He <xie.he.0141@gmail.com>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Eric Dumazet <edumazet@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Willem de Bruijn <willemb@google.com>, 
 syzbot+8328573e4d0514392471@syzkaller.appspotmail.com, 
 linux-doc@vger.kernel.org, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, linux-x25@vger.kernel.org, 
 syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145501; l=2021;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=7XmQEfykwsqaZDHi9fsBVhsMV8OOY1zXSj3RY2ZcqQ0=;
 b=UydGWL3/w+EnMsA+7laXFEFnHA/SLORCXrxAFAIhT0nHPe4wnRCpKxHmpWNUmsIfrCWAXj9Nu
 iWN3U6SljpvCF+5u1YxnT4iUOAX+eXpHg8UJUI7X3hq4sgGT0C3KnMF
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lapbeth queues LAPB's indications on rx_queue and passes them up from
its NAPI poll. Nothing limits that queue, so it grows when a peer
makes LAPB produce indications faster than the poll delivers them.
The transmit change later in this series makes that easier to hit.

Drop received frames in lapbeth_rcv() once the queue reaches
netdev_max_backlog, the limit netif_rx() applied before the commit
below. The frame is dropped before LAPB sees it, so the peer retransmits
it and nothing LAPB has accepted is lost. Purge the queue on close, so
stale entries don't count against the limit after the device is
reopened.

Fixes: 514e1150da9c ("net: x25: Queue received packets in the drivers instead of per-CPU queues")
Signed-off-by: Yu Gao <SuperSkidder@qq.com>
---
 drivers/net/wan/lapbether.c | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/drivers/net/wan/lapbether.c b/drivers/net/wan/lapbether.c
index c3630a8..ab71afa 100644
--- a/drivers/net/wan/lapbether.c
+++ b/drivers/net/wan/lapbether.c
@@ -39,6 +39,7 @@
 #include <linux/lapb.h>
 #include <linux/init.h>
 
+#include <net/hotdata.h>
 #include <net/netdev_lock.h>
 #include <net/x25device.h>
 
@@ -132,6 +133,16 @@ static int lapbeth_rcv(struct sk_buff *skb, struct net_device *dev,
 	if (!lapbeth->up)
 		goto drop_unlock;
 
+	/* A frame dropped before LAPB sees it is like one lost on the wire,
+	 * and the peer retransmits it. This keeps a peer from growing
+	 * rx_queue without limit.
+	 */
+	if (skb_queue_len_lockless(&lapbeth->rx_queue) >=
+	    READ_ONCE(net_hotdata.max_backlog)) {
+		DEV_STATS_INC(lapbeth->axdev, rx_dropped);
+		goto drop_unlock;
+	}
+
 	len = skb->data[0] + skb->data[1] * 256;
 	dev->stats.rx_packets++;
 	dev->stats.rx_bytes += len;
@@ -352,6 +363,7 @@ static int lapbeth_close(struct net_device *dev)
 		pr_err("lapb_unregister error: %d\n", err);
 
 	napi_disable(&lapbeth->napi);
+	skb_queue_purge(&lapbeth->rx_queue);
 
 	return 0;
 }

-- 
Git-157)

