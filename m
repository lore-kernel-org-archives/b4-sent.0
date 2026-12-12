From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:33:12 +0100
Subject: [PATCH net 3/3] net: mctp: i2c: make mctp_i2c_midev_free()
 idempotent on register error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i2c-v1-3-2519d7c1b93d@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067992; l=3106;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=u50RXP9BWcj+8PFZa46GXg4Atezgby6NVzQFEkYTYLk=;
 b=qYCdsUrHBoCfa5lBcM6OprIKquVafp/OPVlosjrZRWTI9bhraPToUpiwlP0QN7xYjvtV3pel4
 gwOr1Xj4fjbCvmp9Gr7Dc9Ndl+i5az8HKjbqdb4mCu3J9y6q2Oe/Ba9
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In mctp_i2c_add_netdev(), if mctp_register_netdev() fails after
register_netdevice() has reached rollback ndo_uninit,
mctp_i2c_ndo_uninit() calls mctp_i2c_midev_free(midev) once and the
error path in mctp_i2c_add_netdev() then calls
mctp_i2c_midev_free(midev) a second time, corrupting
list_del(&midev->list) and double-putting midev->adapter and
mcli->client.

Use list_del_init(&midev->list) and clear midev->adapter and
midev->client after dropping their device references so
mctp_i2c_midev_free() is safe whether ndo_uninit has already run or
registration failed earlier.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5); the post-ndo_init register_netdevice()
failure path was not triggered directly, and the patch was
compile-tested (W=1) and tested against net/mctp KUnit tests
(CONFIG_MCTP_TEST=y) on net/main and regression-tested on an integration
kernel across mctp-i2c register/unregister cycles under 2-SMP
qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical
MCTP-over-I2C endpoint hardware attached).

Fixes: f5b8abf9fc3d ("mctp i2c: MCTP I2C binding driver")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i2c.c | 32 +++++++++++++++++++++-----------
 1 file changed, 21 insertions(+), 11 deletions(-)

diff --git a/drivers/net/mctp/mctp-i2c.c b/drivers/net/mctp/mctp-i2c.c
index cb92562ff673..54952eeb2fc2 100644
--- a/drivers/net/mctp/mctp-i2c.c
+++ b/drivers/net/mctp/mctp-i2c.c
@@ -812,16 +812,20 @@ static void mctp_i2c_midev_free(struct mctp_i2c_dev *midev)
 	WARN_ON_ONCE(midev->i2c_lock_count);
 	spin_unlock_irqrestore(&midev->lock, flags);
 
-	/* Remove the netdev from the parent i2c client. */
-	spin_lock_irqsave(&mcli->sel_lock, flags);
-	list_del(&midev->list);
-	if (mcli->sel == midev) {
-		struct mctp_i2c_dev *first;
-
-		first = list_first_entry_or_null(&mcli->devs, struct mctp_i2c_dev, list);
-		__mctp_i2c_device_select(mcli, first);
+	if (mcli) {
+		/* Remove the netdev from the parent i2c client. */
+		spin_lock_irqsave(&mcli->sel_lock, flags);
+		list_del_init(&midev->list);
+		if (mcli->sel == midev) {
+			struct mctp_i2c_dev *first;
+
+			first = list_first_entry_or_null(&mcli->devs,
+							 struct mctp_i2c_dev,
+							 list);
+			__mctp_i2c_device_select(mcli, first);
+		}
+		spin_unlock_irqrestore(&mcli->sel_lock, flags);
 	}
-	spin_unlock_irqrestore(&mcli->sel_lock, flags);
 
 	__skb_queue_head_init(&purge_q);
 	spin_lock_irqsave(&midev->tx_queue.lock, flags);
@@ -832,8 +836,14 @@ static void mctp_i2c_midev_free(struct mctp_i2c_dev *midev)
 	spin_unlock_irqrestore(&midev->tx_queue.lock, flags);
 
 	__skb_queue_purge(&purge_q);
-	put_device(&midev->adapter->dev);
-	put_device(&mcli->client->dev);
+	if (midev->adapter) {
+		put_device(&midev->adapter->dev);
+		midev->adapter = NULL;
+	}
+	if (mcli) {
+		put_device(&mcli->client->dev);
+		midev->client = NULL;
+	}
 }
 
 /* Stops, unregisters, and frees midev */

-- 
Git-157)

