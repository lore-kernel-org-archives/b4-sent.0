From: Yu Gao <SuperSkidder@qq.com>
Date: Sun, 06 Dec 2026 17:48:53 -0800
Subject: [PATCH net v4 3/3] net: lapb: don't transmit lapbeth frames under
 lapb->lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-lapb-unlock-v4-v4-3-f439202955d6@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796608132; l=10852;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=zpUuQoZzTfvPI30lJJ4BVIqx0NNsaom98ostXEIij40=;
 b=XRDc28ooFNxPrXjGBI16xfeV/v0GcaspeW4swui+aNla3NFSViOvBwUMmISeRFprvqGkOGsmt
 UfFnTUyupN2CpEuk2HMN5zFSSfg4YuVaHatKZa9wVRGMiuYVAjAi3tb
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LAPB calls the data_transmit() callback with lapb->lock held. lapbeth
passes the frame to dev_queue_xmit(), and if the underlying device is
a tunnel routed back through a lapbeth device, the frame re-enters
lapbeth_xmit() and LAPB under the TX lock and up_lock. syzbot reports:

  lapb_list_lock --> &lapb->lock --> _xmit_X25#2
  lapb_list_lock --> _xmit_X25#2 --> &lapbeth->up_lock

A frame that comes back to the device it was sent from deadlocks on
up_lock.

Add a defer_transmit flag to lapb_register_struct and set it in
lapbeth. With it, LAPB queues the frame on a per-instance FIFO, and a
BH work item passes it to data_transmit() without lapb->lock. Frames
are sent from one context at a time, so they stay in order.

The FIFO holds at most 256 frames; a frame beyond that is dropped like
one lost on the line and counted in tx_dropped. The work passes at
most 64 frames per run.

Each frame records the TX recursion level at which it was queued and
is passed to the driver at that level, as before, so a transmit loop
through LAPB still ends at XMIT_RECURSION_LIMIT.

On NETDEV_GOING_DOWN, LAPB keeps room in the FIFO for the DISC,
disables the work and passes the queued frames to the driver itself,
so that the DISC goes out before ndo_stop.

hdlc_x25 does not set the flag and is called as before; its
data_transmit() hands the frame to the hardware driver.

With this series, the syzbot reproducers no longer report lock cycles,
and a frame looped back through a tunnel is dropped at the recursion
limit. hdlc_x25 was only build-tested.

Fixes: b491e6a7391e ("net: lapb: Add locking to the lapb module")
Suggested-by: Willem de Bruijn <willemb@google.com>
Reported-by: syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=059a2795ad4cff2a2695
Reported-by: syzbot+8328573e4d0514392471@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=8328573e4d0514392471
Signed-off-by: Yu Gao <SuperSkidder@qq.com>
---
 Documentation/networking/lapb-module.rst | 22 +++++++--
 drivers/net/wan/lapbether.c              |  1 +
 include/linux/lapb.h                     |  6 +++
 include/net/lapb.h                       |  9 ++++
 net/lapb/lapb_iface.c                    | 83 +++++++++++++++++++++++++++++---
 5 files changed, 111 insertions(+), 10 deletions(-)

diff --git a/Documentation/networking/lapb-module.rst b/Documentation/networking/lapb-module.rst
index ff586bc9f..e9099c459 100644
--- a/Documentation/networking/lapb-module.rst
+++ b/Documentation/networking/lapb-module.rst
@@ -47,12 +47,13 @@ of the LAPB module::
 		void (*disconnect_indication)(int token, int reason);
 		int  (*data_indication)(int token, struct sk_buff *skb);
 		void (*data_transmit)(int token, struct sk_buff *skb);
+		bool defer_transmit;
 	};
 
-Each member of this structure corresponds to a function in the device driver
-that is called when a particular event in the LAPB module occurs. These will
-be described in detail below. If a callback is not required (!!) then a NULL
-may be substituted.
+Each member of this structure except the last corresponds to a function in
+the device driver that is called when a particular event in the LAPB module
+occurs. These will be described in detail below. If a callback is not
+required (!!) then a NULL may be substituted.
 
 
 LAPB Parameter Structure
@@ -303,3 +304,16 @@ This is called by the LAPB module when data is to be transmitted to the
 remote system by the device driver. The skbuff becomes the property of the
 device driver and the LAPB module will not perform any more actions on it.
 The skb->data pointer will be pointing to the first byte of the LAPB header.
+
+::
+
+    bool defer_transmit;
+
+This is not a callback. A device driver whose data_transmit passes the frame
+to another network device, for example by calling dev_queue_xmit(), sets it
+to true, because such a frame can come back into the LAPB module. LAPB then
+does not call data_transmit with its internal lock held. It queues each frame
+and calls data_transmit later, with bottom halves disabled, one frame at a
+time and in the order the frames were queued. Up to 256 frames can wait for
+the driver; a frame beyond that is dropped, like a frame lost on the line.
+Frames that are still waiting when the driver calls lapb_unregister are freed.
diff --git a/drivers/net/wan/lapbether.c b/drivers/net/wan/lapbether.c
index ce877d57c..f648098a7 100644
--- a/drivers/net/wan/lapbether.c
+++ b/drivers/net/wan/lapbether.c
@@ -355,6 +355,7 @@ static const struct lapb_register_struct lapbeth_callbacks = {
 	.disconnect_indication   = lapbeth_disconnected,
 	.data_indication         = lapbeth_data_indication,
 	.data_transmit           = lapbeth_data_transmit,
+	.defer_transmit          = true,
 };
 
 /* open/close a device
diff --git a/include/linux/lapb.h b/include/linux/lapb.h
index b5333f941..eaa8b20d5 100644
--- a/include/linux/lapb.h
+++ b/include/linux/lapb.h
@@ -36,6 +36,12 @@ struct lapb_register_struct {
 	void (*disconnect_indication)(struct net_device *dev, int reason);
 	int  (*data_indication)(struct net_device *dev, struct sk_buff *skb);
 	void (*data_transmit)(struct net_device *dev, struct sk_buff *skb);
+	/* Set this if data_transmit() passes the frame to another network
+	 * device, for example with dev_queue_xmit(), from where it can come
+	 * back into LAPB. LAPB then queues the frames and calls
+	 * data_transmit() later, without its lock held.
+	 */
+	bool defer_transmit;
 };
 
 struct lapb_parms_struct {
diff --git a/include/net/lapb.h b/include/net/lapb.h
index 6c0742064..b83c1c222 100644
--- a/include/net/lapb.h
+++ b/include/net/lapb.h
@@ -3,6 +3,7 @@
 #define _LAPB_H 
 #include <linux/lapb.h>
 #include <linux/refcount.h>
+#include <linux/workqueue.h>
 
 #define	LAPB_HEADER_LEN MAX_HEADER		/* LAPB over Ethernet + a bit more */
 
@@ -66,6 +67,12 @@ enum {
 #define	LAPB_SMODULUS	8
 #define	LAPB_EMODULUS	128
 
+/* Deferred transmit: frames that can wait for the driver, about two full
+ * extended windows, and frames passed to the driver per run of the work.
+ */
+#define	LAPB_TX_QUEUE_MAX		256
+#define	LAPB_TX_QUOTA			64
+
 /*
  *	Information about the current frame.
  */
@@ -97,6 +104,8 @@ struct lapb_cb {
 	/* Internal control information */
 	struct sk_buff_head	write_queue;
 	struct sk_buff_head	ack_queue;
+	struct sk_buff_head	tx_queue;
+	struct work_struct	tx_work;
 	unsigned char		window;
 	const struct lapb_register_struct *callbacks;
 
diff --git a/net/lapb/lapb_iface.c b/net/lapb/lapb_iface.c
index 1af36fd50..98dc392da 100644
--- a/net/lapb/lapb_iface.c
+++ b/net/lapb/lapb_iface.c
@@ -105,6 +105,41 @@ static struct lapb_cb *lapb_devtostruct(struct net_device *dev)
 
 	return rc;
 }
+
+/* The TX recursion level at which a frame was queued. */
+#define LAPB_TX_DEPTH(skb) ((skb)->cb[0])
+
+/* Pass up to @quota queued frames to the driver, each at the TX recursion
+ * level it was queued at, so that a frame looping through LAPB still runs
+ * into XMIT_RECURSION_LIMIT. The callers are the transmit work and
+ * lapb_device_event() while it has the work disabled, so the driver sees
+ * one data_transmit() call at a time and the frames stay in order.
+ */
+static void lapb_xmit_queued(struct lapb_cb *lapb, int quota)
+{
+	struct sk_buff *skb;
+
+	while (quota-- > 0 && (skb = skb_dequeue(&lapb->tx_queue))) {
+		int depth = LAPB_TX_DEPTH(skb);
+		int i;
+
+		for (i = 0; i < depth; i++)
+			dev_xmit_recursion_inc();
+		lapb->callbacks->data_transmit(lapb->dev, skb);
+		for (i = 0; i < depth; i++)
+			dev_xmit_recursion_dec();
+	}
+}
+
+static void lapb_tx_work(struct work_struct *work)
+{
+	struct lapb_cb *lapb = container_of(work, struct lapb_cb, tx_work);
+
+	lapb_xmit_queued(lapb, LAPB_TX_QUOTA);
+	if (!skb_queue_empty_lockless(&lapb->tx_queue))
+		queue_work(system_bh_wq, &lapb->tx_work);
+}
+
 /*
  *	Create an empty LAPB control block.
  */
@@ -117,6 +152,8 @@ static struct lapb_cb *lapb_create_cb(void)
 
 	skb_queue_head_init(&lapb->write_queue);
 	skb_queue_head_init(&lapb->ack_queue);
+	skb_queue_head_init(&lapb->tx_queue);
+	INIT_WORK(&lapb->tx_work, lapb_tx_work);
 
 	timer_setup(&lapb->t1timer, NULL, 0);
 	timer_setup(&lapb->t2timer, NULL, 0);
@@ -199,6 +236,10 @@ int lapb_unregister(struct net_device *dev)
 	timer_delete_sync(&lapb->t1timer);
 	timer_delete_sync(&lapb->t2timer);
 
+	/* Stop the transmit work and drop what it has not sent */
+	disable_work_sync(&lapb->tx_work);
+	skb_queue_purge(&lapb->tx_queue);
+
 	lapb_put(lapb);
 	return LAPB_OK;
 out:
@@ -439,16 +480,28 @@ int lapb_data_indication(struct lapb_cb *lapb, struct sk_buff *skb)
 	return NET_RX_SUCCESS; /* For now; must be != NET_RX_DROP */
 }
 
+/* Returns 0 if the frame was not taken. */
 int lapb_data_transmit(struct lapb_cb *lapb, struct sk_buff *skb)
 {
-	int used = 0;
+	lockdep_assert_held(&lapb->lock);
 
-	if (lapb->callbacks->data_transmit) {
+	if (!lapb->callbacks->data_transmit)
+		return 0;
+
+	if (!lapb->callbacks->defer_transmit) {
 		lapb->callbacks->data_transmit(lapb->dev, skb);
-		used = 1;
+		return 1;
+	}
+
+	if (skb_queue_len_lockless(&lapb->tx_queue) >= LAPB_TX_QUEUE_MAX) {
+		DEV_STATS_INC(lapb->dev, tx_dropped);
+		return 0;
 	}
 
-	return used;
+	LAPB_TX_DEPTH(skb) = dev_recursion_level();
+	skb_queue_tail(&lapb->tx_queue, skb);
+	queue_work(system_bh_wq, &lapb->tx_work);
+	return 1;
 }
 
 /* Handle device status changes. */
@@ -488,8 +541,14 @@ static int lapb_device_event(struct notifier_block *this, unsigned long event,
 		}
 		break;
 	case NETDEV_GOING_DOWN:
-		if (netif_carrier_ok(dev))
-			__lapb_disconnect_request(lapb);
+		if (!netif_carrier_ok(dev))
+			break;
+		/* Keep room for the DISC */
+		if (skb_queue_len_lockless(&lapb->tx_queue) >= LAPB_TX_QUEUE_MAX) {
+			kfree_skb(skb_dequeue_tail(&lapb->tx_queue));
+			DEV_STATS_INC(dev, tx_dropped);
+		}
+		__lapb_disconnect_request(lapb);
 		break;
 	case NETDEV_DOWN:
 		lapb_dbg(0, "(%p) Interface down: %s\n", dev, dev->name);
@@ -525,6 +584,18 @@ static int lapb_device_event(struct notifier_block *this, unsigned long event,
 	}
 
 	spin_unlock_bh(&lapb->lock);
+
+	if (event == NETDEV_GOING_DOWN && lapb->callbacks->defer_transmit) {
+		/* Pass the queued frames, such as the DISC, to the driver
+		 * before the device closes.
+		 */
+		disable_work_sync(&lapb->tx_work);
+		local_bh_disable();
+		lapb_xmit_queued(lapb, LAPB_TX_QUEUE_MAX);
+		local_bh_enable();
+		enable_and_queue_work(system_bh_wq, &lapb->tx_work);
+	}
+
 	lapb_put(lapb);
 	return NOTIFY_DONE;
 }

-- 
Git-157)

