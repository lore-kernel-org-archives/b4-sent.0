From: Yu Gao <SuperSkidder@qq.com>
Date: Sun, 06 Dec 2026 17:48:52 -0800
Subject: [PATCH net v4 2/3] net: lapbether: bound the receive queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-lapb-unlock-v4-v4-2-f439202955d6@qq.com>
References: <20261206-lapb-unlock-v4-v4-0-f439202955d6@qq.com>
In-Reply-To: <20261206-lapb-unlock-v4-v4-0-f439202955d6@qq.com>
To: netdev@vger.kernel.org, Martin Schiller <ms@dev.tdt.de>
Cc: Eric Dumazet <edumazet@kernel.org>, Hillf Danton <hdanton@sina.com>, 
 Simon Horman <horms@kernel.org>, Xie He <xie.he.0141@gmail.com>, 
 linux-doc@vger.kernel.org, 
 syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com, 
 Jakub Kicinski <kuba@kernel.org>, linux-x25@vger.kernel.org, 
 "David S. Miller" <davem@davemloft.net>, 
 syzbot+8328573e4d0514392471@syzkaller.appspotmail.com, 
 Shuah Khan <skhan@linuxfoundation.org>, Jonathan Corbet <corbet@lwn.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, Randy Dunlap <rdunlap@infradead.org>, 
 Willem de Bruijn <willemb@google.com>, Paolo Abeni <pabeni@redhat.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796608132; l=5151;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=VTPe6N48ZPPFvmjKogQy4gGP1gnU1DjhBVPYR8koEXk=;
 b=2B53Oc/EDOAHvlq3w8FoaYKCQueFRQsR1Ou3UtwiVMGoprMkh1xoay/1h3ZmqQmOWl4ecSjee
 8Fek1nN/XRQCKEl2xNjiMBqrrH30ZNN4ecC8A0QBRosic0xWZBntCgD
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lapbeth queues LAPB's indications on rx_queue and passes them up from
its NAPI poll. Nothing limits that queue since the commit below, so it
grows when indications are produced faster than the poll delivers
them. The next patch makes that easier to hit: with it, a peer
flooding SABM and DISC kept the queue growing. With this patch the
queue stays bounded in that test.

Refuse a data frame once rx_queue is longer than netdev_max_backlog.
LAPB then does not acknowledge it and the peer sends it again.

Never refuse a connect or disconnect indication, but let it replace
the ones at the tail of the queue that it makes irrelevant: a
disconnect replaces any of them, a connect only another connect. The
X.25 layer ends up in the same link state, and at most two of them
follow the last data frame.

Purge the queue on close, so that stale entries are neither delivered
nor counted against the limit after the device is reopened.

Fixes: 514e1150da9c ("net: x25: Queue received packets in the drivers instead of per-CPU queues")
Signed-off-by: Yu Gao <SuperSkidder@qq.com>
---
 drivers/net/wan/lapbether.c | 63 ++++++++++++++++++++++++++++++++++++++-------
 1 file changed, 53 insertions(+), 10 deletions(-)

diff --git a/drivers/net/wan/lapbether.c b/drivers/net/wan/lapbether.c
index c3630a829..ce877d57c 100644
--- a/drivers/net/wan/lapbether.c
+++ b/drivers/net/wan/lapbether.c
@@ -39,6 +39,7 @@
 #include <linux/lapb.h>
 #include <linux/init.h>
 
+#include <net/hotdata.h>
 #include <net/netdev_lock.h>
 #include <net/x25device.h>
 
@@ -158,9 +159,56 @@ static int lapbeth_rcv(struct sk_buff *skb, struct net_device *dev,
 	return 0;
 }
 
-static int lapbeth_data_indication(struct net_device *dev, struct sk_buff *skb)
+/* Queue an indication for the X.25 layer.
+ *
+ * A data frame is refused once the queue is longer than netdev_max_backlog.
+ * LAPB then leaves the frame unacknowledged and the peer sends it again.
+ *
+ * A link state change is never refused. It replaces the link state changes
+ * at the tail of the queue that no longer matter once it is delivered, so
+ * that those cannot pile up either.
+ */
+static int lapbeth_queue_rx(struct net_device *dev, struct sk_buff *skb)
 {
 	struct lapbethdev *lapbeth = netdev_priv(dev);
+	struct sk_buff_head replaced, *queue;
+	u8 type = skb->data[0];
+	struct sk_buff *tail;
+	unsigned long flags;
+
+	queue = &lapbeth->rx_queue;
+	__skb_queue_head_init(&replaced);
+
+	spin_lock_irqsave(&queue->lock, flags);
+	if (type == X25_IFACE_DATA) {
+		if (skb_queue_len(queue) > READ_ONCE(net_hotdata.max_backlog)) {
+			spin_unlock_irqrestore(&queue->lock, flags);
+			DEV_STATS_INC(dev, rx_dropped);
+			kfree_skb(skb);
+			return NET_RX_DROP;
+		}
+	} else {
+		/* A disconnect replaces any link state change, a connect
+		 * only another connect.
+		 */
+		while ((tail = skb_peek_tail(queue)) &&
+		       (tail->data[0] == X25_IFACE_CONNECT ||
+			(tail->data[0] == X25_IFACE_DISCONNECT &&
+			 type == X25_IFACE_DISCONNECT))) {
+			__skb_unlink(tail, queue);
+			__skb_queue_tail(&replaced, tail);
+		}
+	}
+	__skb_queue_tail(queue, skb);
+	spin_unlock_irqrestore(&queue->lock, flags);
+
+	__skb_queue_purge(&replaced);
+	napi_schedule(&lapbeth->napi);
+	return NET_RX_SUCCESS;
+}
+
+static int lapbeth_data_indication(struct net_device *dev, struct sk_buff *skb)
+{
 	unsigned char *ptr;
 
 	if (skb_cow(skb, 1)) {
@@ -175,9 +223,7 @@ static int lapbeth_data_indication(struct net_device *dev, struct sk_buff *skb)
 
 	skb->protocol = x25_type_trans(skb, dev);
 
-	skb_queue_tail(&lapbeth->rx_queue, skb);
-	napi_schedule(&lapbeth->napi);
-	return NET_RX_SUCCESS;
+	return lapbeth_queue_rx(dev, skb);
 }
 
 /*	Send a LAPB frame via an ethernet interface
@@ -262,7 +308,6 @@ static void lapbeth_data_transmit(struct net_device *ndev, struct sk_buff *skb)
 
 static void lapbeth_connected(struct net_device *dev, int reason)
 {
-	struct lapbethdev *lapbeth = netdev_priv(dev);
 	unsigned char *ptr;
 	struct sk_buff *skb = __dev_alloc_skb(1, GFP_ATOMIC | __GFP_NOMEMALLOC);
 
@@ -274,13 +319,11 @@ static void lapbeth_connected(struct net_device *dev, int reason)
 
 	skb->protocol = x25_type_trans(skb, dev);
 
-	skb_queue_tail(&lapbeth->rx_queue, skb);
-	napi_schedule(&lapbeth->napi);
+	lapbeth_queue_rx(dev, skb);
 }
 
 static void lapbeth_disconnected(struct net_device *dev, int reason)
 {
-	struct lapbethdev *lapbeth = netdev_priv(dev);
 	unsigned char *ptr;
 	struct sk_buff *skb = __dev_alloc_skb(1, GFP_ATOMIC | __GFP_NOMEMALLOC);
 
@@ -292,8 +335,7 @@ static void lapbeth_disconnected(struct net_device *dev, int reason)
 
 	skb->protocol = x25_type_trans(skb, dev);
 
-	skb_queue_tail(&lapbeth->rx_queue, skb);
-	napi_schedule(&lapbeth->napi);
+	lapbeth_queue_rx(dev, skb);
 }
 
 /*	Set AX.25 callsign
@@ -352,6 +394,7 @@ static int lapbeth_close(struct net_device *dev)
 		pr_err("lapb_unregister error: %d\n", err);
 
 	napi_disable(&lapbeth->napi);
+	skb_queue_purge(&lapbeth->rx_queue);
 
 	return 0;
 }

-- 
Git-157)

