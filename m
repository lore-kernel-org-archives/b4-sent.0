From: Felix Marti <felixmarti@microsoft.com>
Date: Sun, 13 Dec 2026 13:21:26 +0100
Subject: [PATCH net-next v2 2/3] net: mctp: i3c: don't deadlock bus removal
 against a pending TX
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-net-mctp-i3c-v2-2-f9e8ad8b04b0@microsoft.com>
References: <20261213-net-mctp-i3c-v2-0-f9e8ad8b04b0@microsoft.com>
In-Reply-To: <20261213-net-mctp-i3c-v2-0-f9e8ad8b04b0@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164486; l=2939;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=sUm3M/6S7hl7xTXF5T5A5eDATmKnRTk3tob/gI++DFQ=;
 b=mF9ZsKMThKJEHHmE1POREbFE3d+6BjHaLhC5BOpaDcbvtKE0IPmL59f7VIsD/KNctBSG2U3eh
 zLwGBzCxFHjCeJfn8GPMvJYZXU1TSa0rllwXYmrPL/XJh8hjCcXDR9Q
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bus removal holds busdevs_lock while it unregisters the netdev:

  mctp_i3c_notify_bus_remove()            /* takes busdevs_lock */
    mctp_i3c_bus_remove()
      mctp_unregister_netdev()
        mctp_i3c_ndo_uninit()
          mctp_i3c_bus_free()
            kthread_stop(mbus->tx_thread)

If the TX thread has just taken an skb, it calls mctp_i3c_lookup(),
which waits for busdevs_lock. kthread_stop() then waits for the TX
thread forever, and bus removal hangs. Module unload, which goes
through mctp_i3c_bus_remove_all(), has the same problem.

Since commit a7c01fa93aeb ("signal: break out of wait loops on
kthread_stop()"), kthread_stop() makes signal_pending() true for the
thread being stopped. Take busdevs_lock in mctp_i3c_lookup() with
mutex_lock_interruptible() and return NULL when interrupted. The caller
already drops the packet when the lookup fails, and the TX loop then
sees kthread_should_stop() and exits.

busdevs_lock is shared by all buses, so a TX thread can still wait
while another bus is being added or removed. Cross-bus serialization
and the locking around IBI draining are unchanged by this patch.

The hang was found during an AI-assisted code audit (GitHub Copilot),
which also drafted this fix and the test module used below. I
reproduced it in QEMU (ast2600-evb, PROVE_LOCKING) with an out-of-tree
module that registers a mock I3C controller. The module holds RTNL so
that bus removal waits with busdevs_lock held, queues a packet, and
then releases RTNL. Without this patch, the hung task dump shows the TX
thread waiting for busdevs_lock and the remover waiting in
kthread_stop() while holding that mutex and RTNL. With it, all 25
removals completed; the module did not count how many lookups were
interrupted.

Fixes: c8755b29b58e ("mctp i3c: MCTP I3C driver")
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i3c.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index f21ef8d82c30..f2ba4217c877 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -344,13 +344,18 @@ static void mctp_i3c_remove(struct i3c_device *i3c)
 	mutex_unlock(&busdevs_lock);
 }
 
-/* Returns the device for an address, with mi->lock held */
+/* Returns the device for an address, with mi->lock held.
+ * Returns NULL if no device matches, or if kthread_stop() interrupts the
+ * wait for busdevs_lock. The bus removal path holds busdevs_lock while it
+ * stops this thread.
+ */
 static struct mctp_i3c_device *
 mctp_i3c_lookup(struct mctp_i3c_bus *mbus, u64 pid)
 {
 	struct mctp_i3c_device *mi = NULL, *ret = NULL;
 
-	mutex_lock(&busdevs_lock);
+	if (mutex_lock_interruptible(&busdevs_lock))
+		return NULL;
 	list_for_each_entry(mi, &mbus->devs, list)
 		if (mi->pid == pid) {
 			ret = mi;

-- 
Git-157)

