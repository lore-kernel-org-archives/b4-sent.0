From: Felix Marti <felixmarti@microsoft.com>
Date: Mon, 14 Dec 2026 22:56:23 +0100
Subject: [PATCH net-next v3 3/3] net: mctp: i3c: don't free mi while the TX
 thread is still unlocking it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-net-mctp-i3c-v3-3-1a2e037c7a35@microsoft.com>
References: <20261214-net-mctp-i3c-v3-0-1a2e037c7a35@microsoft.com>
In-Reply-To: <20261214-net-mctp-i3c-v3-0-1a2e037c7a35@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Simon Horman <horms@kernel.org>, 
 Sam Agazaryan <samagazaryan@google.com>, Frank Li <Frank.Li@nxp.com>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 linux-i3c@lists.infradead.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797285383; l=4645;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=Gebn6HnwdsR7EryQbF8alQK47H3VUjSqH7C5UM4ufQc=;
 b=ATc4KbnVBNXFhilJCAcKpVmSQZF+lB0KFYjy8MA49YYiTy9jNAZEnHu6Iy0UC4J6J1MfUGfL5
 qKpxOthI8JjDHP8t5DdZncRFcg3gkoOlkjY2QtP2+fCDwRD4TwkHO5H
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_i3c_remove_device() waits for the TX thread by taking and
releasing mi->lock, and then frees mi. That is not enough. In the
contended, non-handoff case, the unlocking TX thread clears the owner
and then still uses the mutex: it takes lock->wait_lock to wake the
waiter. Disabling preemption on the unlocking CPU does not stop a
remover on another CPU from acquiring the mutex and freeing mi in that
window. Documentation/locking/mutex-design.rst says that callers of
mutex_unlock() must keep the mutex alive until mutex_unlock() has
returned.

Bus removal is not affected, since mctp_i3c_bus_free() stops the TX
thread before it removes the devices. Driver unbind is affected:
mctp_i3c_remove() runs while the TX thread is still active, both for
an unbind of one device and for module unload, which unregisters the
driver before it removes the buses.

Give mctp_i3c_device a reference count. The bus device list owns one
reference. mctp_i3c_lookup() takes another under busdevs_lock, and
mctp_i3c_xmit() drops it after mutex_unlock() has returned.
mctp_i3c_remove_device() keeps the lock handshake that waits for an
in-flight transfer, but drops the list reference instead of freeing mi
directly.

Sashiko pointed this out on v1 of this series. The fix was drafted with
GitHub Copilot and reviewed by me. I tested it in QEMU (ast2600-evb, not
physical hardware) with an out-of-tree module that starts an endpoint
unbind after a TX transfer has reached a mock I3C controller. Across
five boots, 100 unbinds and 25 bus removals completed with KASAN and
lockdep enabled and no errors reported. The test did not determine
which thread dropped the last reference, and the original
use-after-free was not reproduced.

Fixes: c8755b29b58e ("mctp i3c: MCTP I3C driver")
Reviewed-by: Matt Johnston <matt@codeconstruct.com.au>
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i3c.c | 26 +++++++++++++++++++++++---
 1 file changed, 23 insertions(+), 3 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index f2ba4217c877..37e5d2213e85 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -10,6 +10,7 @@
 
 #include <linux/module.h>
 #include <linux/netdevice.h>
+#include <linux/refcount.h>
 #include <linux/i3c/device.h>
 #include <linux/i3c/master.h>
 #include <linux/if_arp.h>
@@ -76,6 +77,8 @@ struct mctp_i3c_device {
 
 	/* Held while tx_thread is using this device */
 	struct mutex lock;
+	/* One ref for the list, one held by TX until mutex_unlock() returns */
+	refcount_t refs;
 
 	/* Whether BCR indicates MDB is present in IBI */
 	bool have_mdb;
@@ -266,6 +269,7 @@ __must_hold(&busdevs_lock)
 	mi->mbus = mbus;
 	mi->i3c = i3c;
 	mutex_init(&mi->lock);
+	refcount_set(&mi->refs, 1);
 	list_add(&mi->list, &mbus->devs);
 
 	i3cdev_set_drvdata(i3c, mi);
@@ -308,6 +312,17 @@ static int mctp_i3c_probe(struct i3c_device *i3c)
 	return rc;
 }
 
+static void mctp_i3c_device_get(struct mctp_i3c_device *mi)
+{
+	refcount_inc(&mi->refs);
+}
+
+static void mctp_i3c_device_put(struct mctp_i3c_device *mi)
+{
+	if (refcount_dec_and_test(&mi->refs))
+		kfree(mi);
+}
+
 static void mctp_i3c_remove_device(struct mctp_i3c_device *mi)
 __must_hold(&busdevs_lock)
 {
@@ -327,7 +342,8 @@ __must_hold(&busdevs_lock)
 
 	/* Safe to unlock after removing from the list */
 	mutex_unlock(&mi->lock);
-	kfree(mi);
+	/* tx_thread may still be returning from mutex_unlock(&mi->lock) */
+	mctp_i3c_device_put(mi);
 }
 
 static void mctp_i3c_remove(struct i3c_device *i3c)
@@ -344,7 +360,8 @@ static void mctp_i3c_remove(struct i3c_device *i3c)
 	mutex_unlock(&busdevs_lock);
 }
 
-/* Returns the device for an address, with mi->lock held.
+/* Returns the device for an address, with mi->lock held and a reference
+ * that the caller drops with mctp_i3c_device_put() after unlocking.
  * Returns NULL if no device matches, or if kthread_stop() interrupts the
  * wait for busdevs_lock. The bus removal path holds busdevs_lock while it
  * stops this thread.
@@ -359,6 +376,7 @@ mctp_i3c_lookup(struct mctp_i3c_bus *mbus, u64 pid)
 	list_for_each_entry(mi, &mbus->devs, list)
 		if (mi->pid == pid) {
 			ret = mi;
+			mctp_i3c_device_get(mi);
 			mutex_lock(&mi->lock);
 			break;
 		}
@@ -427,8 +445,10 @@ static void mctp_i3c_xmit(struct mctp_i3c_bus *mbus, struct sk_buff *skb)
 	}
 
 out:
-	if (mi)
+	if (mi) {
 		mutex_unlock(&mi->lock);
+		mctp_i3c_device_put(mi);
+	}
 }
 
 static int mctp_i3c_tx_thread(void *data)

-- 
Git-157)

