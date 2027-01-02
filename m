From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 00:32:33 -0500
Subject: [PATCH] staging: most: net: use guard(mutex) for probe_disc_mt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-staging-most-net-clean-v1-1-03bba02725b9@mailum.com>
X-B4-Tracking: v=1; b=H4sIAPCLOGsC/x3MMQqAMAxA0atIZgO1KIJXEYfaxhrQKE0RQby7x
 fEN/z+glJgUhuqBRBcrH1LQ1BX41Ukk5FAM1tjeNMaiZhdZIu6HZhTK6Ddygq33LYWwzHPXQ4n
 PRAvf/3ic3vcDICmOCGgAAAA=
X-Change-ID: 20270102-staging-most-net-clean-4cc4eddfbb57
To: Parthiban Veerasooran <parthiban.veerasooran@microchip.com>, 
 Christian Gromm <christian.gromm@microchip.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-staging@lists.linux.dev, Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798868151; l=4447;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=jm5hU359+qYCBRridOdKq7+nNZvXZReoX1Afw2Wi+/0=;
 b=Ho7CwUd9tcSHkD84GNUpKafeccJSfI7orhDcVBLRBg6zCjmpQCYoqooKawlC/81t2Virb96wb
 5wvSNQWJ7A9DYcXSfqDseN0Ktal4oIK2sclG6D5f9d89+xwkBmqnK6h
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Let guard(mutex) unlock probe_disc_mt when we leave the function so we
can stop jumping to unlock labels and just return errors directly.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 drivers/staging/most/net/net.c | 56 ++++++++++++++----------------------------
 1 file changed, 19 insertions(+), 37 deletions(-)

diff --git a/drivers/staging/most/net/net.c b/drivers/staging/most/net/net.c
index e6e4498d33ab1ae54f7fb53449f21895425f5199..1658adeb4a5582739c0b1ccf3b1e8d3dc3dfff78 100644
--- a/drivers/staging/most/net/net.c
+++ b/drivers/staging/most/net/net.c
@@ -7,6 +7,7 @@
 
 #define pr_fmt(fmt) KBUILD_MODNAME ": " fmt
 
+#include <linux/cleanup.h>
 #include <linux/module.h>
 #include <linux/netdevice.h>
 #include <linux/etherdevice.h>
@@ -175,21 +176,18 @@ static void on_netinfo(struct most_interface *iface,
 static int most_nd_open(struct net_device *dev)
 {
 	struct net_dev_context *nd = netdev_priv(dev);
-	int ret = 0;
 
-	mutex_lock(&probe_disc_mt);
+	guard(mutex)(&probe_disc_mt);
 
 	if (most_start_channel(nd->iface, nd->rx.ch_id, &comp)) {
 		netdev_err(dev, "most_start_channel() failed\n");
-		ret = -EBUSY;
-		goto unlock;
+		return -EBUSY;
 	}
 
 	if (most_start_channel(nd->iface, nd->tx.ch_id, &comp)) {
 		netdev_err(dev, "most_start_channel() failed\n");
 		most_stop_channel(nd->iface, nd->rx.ch_id, &comp);
-		ret = -EBUSY;
-		goto unlock;
+		return -EBUSY;
 	}
 
 	netif_carrier_off(dev);
@@ -201,9 +199,7 @@ static int most_nd_open(struct net_device *dev)
 	if (nd->iface->request_netinfo)
 		nd->iface->request_netinfo(nd->iface, nd->tx.ch_id, on_netinfo);
 
-unlock:
-	mutex_unlock(&probe_disc_mt);
-	return ret;
+	return 0;
 }
 
 static int most_nd_stop(struct net_device *dev)
@@ -299,7 +295,6 @@ static int comp_probe_channel(struct most_interface *iface, int channel_idx,
 	struct net_dev_channel *ch;
 	struct net_device *dev;
 	unsigned long flags;
-	int ret = 0;
 
 	if (!iface)
 		return -EINVAL;
@@ -307,15 +302,13 @@ static int comp_probe_channel(struct most_interface *iface, int channel_idx,
 	if (ccfg->data_type != MOST_CH_ASYNC)
 		return -EINVAL;
 
-	mutex_lock(&probe_disc_mt);
+	guard(mutex)(&probe_disc_mt);
 	nd = get_net_dev(iface);
 	if (!nd) {
 		dev = alloc_netdev(sizeof(struct net_dev_context), "meth%d",
 				   NET_NAME_UNKNOWN, most_nd_setup);
-		if (!dev) {
-			ret = -ENOMEM;
-			goto unlock;
-		}
+		if (!dev)
+			return -ENOMEM;
 
 		nd = netdev_priv(dev);
 		nd->iface = iface;
@@ -330,22 +323,18 @@ static int comp_probe_channel(struct most_interface *iface, int channel_idx,
 		ch = ccfg->direction == MOST_CH_TX ? &nd->tx : &nd->rx;
 		if (ch->linked) {
 			netdev_err(nd->dev, "direction is allocated\n");
-			ret = -EINVAL;
-			goto unlock;
+			return -EINVAL;
 		}
 
 		if (register_netdev(nd->dev)) {
 			netdev_err(nd->dev, "register_netdev() failed\n");
-			ret = -EINVAL;
-			goto unlock;
+			return -EINVAL;
 		}
 	}
 	ch->ch_id = channel_idx;
 	ch->linked = true;
 
-unlock:
-	mutex_unlock(&probe_disc_mt);
-	return ret;
+	return 0;
 }
 
 static int comp_disconnect_channel(struct most_interface *iface,
@@ -354,23 +343,18 @@ static int comp_disconnect_channel(struct most_interface *iface,
 	struct net_dev_context *nd;
 	struct net_dev_channel *ch;
 	unsigned long flags;
-	int ret = 0;
 
-	mutex_lock(&probe_disc_mt);
+	guard(mutex)(&probe_disc_mt);
 	nd = get_net_dev(iface);
-	if (!nd) {
-		ret = -EINVAL;
-		goto unlock;
-	}
+	if (!nd)
+		return -EINVAL;
 
-	if (nd->rx.linked && channel_idx == nd->rx.ch_id) {
+	if (nd->rx.linked && channel_idx == nd->rx.ch_id)
 		ch = &nd->rx;
-	} else if (nd->tx.linked && channel_idx == nd->tx.ch_id) {
+	else if (nd->tx.linked && channel_idx == nd->tx.ch_id)
 		ch = &nd->tx;
-	} else {
-		ret = -EINVAL;
-		goto unlock;
-	}
+	else
+		return -EINVAL;
 
 	if (nd->rx.linked && nd->tx.linked) {
 		spin_lock_irqsave(&list_lock, flags);
@@ -390,9 +374,7 @@ static int comp_disconnect_channel(struct most_interface *iface,
 		free_netdev(nd->dev);
 	}
 
-unlock:
-	mutex_unlock(&probe_disc_mt);
-	return ret;
+	return 0;
 }
 
 static int comp_resume_tx_channel(struct most_interface *iface,

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-staging-most-net-clean-4cc4eddfbb57

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

