From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:33:11 +0100
Subject: [PATCH net 2/3] net: mctp: i2c: prevent freeing embedded
 unlock_marker skb
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i2c-v1-2-2519d7c1b93d@microsoft.com>
References: <20261212-net-mctp-i2c-v1-0-2519d7c1b93d@microsoft.com>
In-Reply-To: <20261212-net-mctp-i2c-v1-0-2519d7c1b93d@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, Simon Horman <horms@kernel.org>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067992; l=4013;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=iSm3prNkmbsRZwF1W3Sj6ft8hdKF33aKHVqjQzJMBc8=;
 b=2vkJIfra47FuG1NTx0KignYTvh+hbSHRPq48pAPcva/nvrCm0I2HA6kwhBTi8nCYJVuWI1W4T
 ABKY0B3tdpUCEbrUdkHnvaD9+ZRlynq8hRZuk9ziZbr7Nkw0W2UNDPM
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_i2c_release_flow() enqueues the embedded struct sk_buff
midev->unlock_marker onto midev->tx_queue to signal mctp_i2c_tx_thread()
to drop the I2C bus lock. If mctp_i2c_tx_thread() exits via
kthread_should_stop() while midev->unlock_marker is queued on
midev->tx_queue (or if mctp_i2c_release_flow() races with netdev
unregistration before netdev_wait_allrefs_any()), mctp_i2c_midev_free()
calls skb_queue_purge(&midev->tx_queue), passing the embedded non-slab
unlock_marker to kfree_skb().

Gate enqueueing unlock_marker on !midev->tx_stopped under
midev->tx_queue.lock (using spin_lock_irqsave() for consistency with
other tx_queue.lock callers), and atomically set midev->tx_stopped,
unlink unlock_marker, and splice remaining real SKBs out of
midev->tx_queue under midev->tx_queue.lock in mctp_i2c_midev_free().

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5). Compile-tested (W=1) and tested
against net/mctp KUnit tests (CONFIG_MCTP_TEST=y) on net/main, and
reproduced on an unpatched baseline and verified on an integration
kernel under 2-SMP qemu-system-arm (-M ast2600-evb,
CONFIG_PROVE_LOCKING=y; no physical MCTP-over-I2C endpoint hardware
attached) using a loadable test module blocking i2c_algorithm.xfer on a
SOM flow packet, invoking release_flow() to queue midev->unlock_marker,
and calling i2c_unregister_device() (triggering "refcount_t: underflow;
use-after-free" in skb_queue_purge_reason() on the unpatched baseline).

Fixes: f5b8abf9fc3d ("mctp i2c: MCTP I2C binding driver")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i2c.c | 29 +++++++++++++++++++++++------
 1 file changed, 23 insertions(+), 6 deletions(-)

diff --git a/drivers/net/mctp/mctp-i2c.c b/drivers/net/mctp/mctp-i2c.c
index 023e2f103b8e..cb92562ff673 100644
--- a/drivers/net/mctp/mctp-i2c.c
+++ b/drivers/net/mctp/mctp-i2c.c
@@ -73,6 +73,8 @@ struct mctp_i2c_dev {
 
 	/* A fake entry in our tx queue to perform an unlock operation */
 	struct sk_buff unlock_marker;
+	/* Protected by tx_queue.lock */
+	bool tx_stopped;
 
 	/* Spinlock protects i2c_lock_count, release_count, allow_rx */
 	spinlock_t lock;
@@ -703,15 +705,21 @@ static void mctp_i2c_release_flow(struct mctp_dev *mdev,
 	spin_unlock_irqrestore(&midev->lock, flags);
 
 	if (queue_release) {
+		bool queued = false;
+
 		/* Ensure we have a release operation queued, through the fake
-		 * marker skb
+		 * marker skb, unless mctp_i2c_midev_free() already drained
+		 * tx_queue.
 		 */
-		spin_lock(&midev->tx_queue.lock);
-		if (!midev->unlock_marker.next)
+		spin_lock_irqsave(&midev->tx_queue.lock, flags);
+		if (!midev->tx_stopped && !midev->unlock_marker.next) {
 			__skb_queue_tail(&midev->tx_queue,
 					 &midev->unlock_marker);
-		spin_unlock(&midev->tx_queue.lock);
-		wake_up(&midev->tx_wq);
+			queued = true;
+		}
+		spin_unlock_irqrestore(&midev->tx_queue.lock, flags);
+		if (queued)
+			wake_up(&midev->tx_wq);
 	}
 }
 
@@ -792,6 +800,7 @@ static struct mctp_i2c_dev *mctp_i2c_midev_init(struct net_device *dev,
 static void mctp_i2c_midev_free(struct mctp_i2c_dev *midev)
 {
 	struct mctp_i2c_client *mcli = midev->client;
+	struct sk_buff_head purge_q;
 	unsigned long flags;
 
 	if (midev->tx_thread) {
@@ -814,7 +823,15 @@ static void mctp_i2c_midev_free(struct mctp_i2c_dev *midev)
 	}
 	spin_unlock_irqrestore(&mcli->sel_lock, flags);
 
-	skb_queue_purge(&midev->tx_queue);
+	__skb_queue_head_init(&purge_q);
+	spin_lock_irqsave(&midev->tx_queue.lock, flags);
+	midev->tx_stopped = true;
+	if (midev->unlock_marker.next)
+		__skb_unlink(&midev->unlock_marker, &midev->tx_queue);
+	skb_queue_splice_init(&midev->tx_queue, &purge_q);
+	spin_unlock_irqrestore(&midev->tx_queue.lock, flags);
+
+	__skb_queue_purge(&purge_q);
 	put_device(&midev->adapter->dev);
 	put_device(&mcli->client->dev);
 }

-- 
Git-157)

