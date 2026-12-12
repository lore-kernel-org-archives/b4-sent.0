From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:38 +0100
Subject: [PATCH net 4/4] net: mctp: i3c: clean up bus resources when netdev
 register fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i3c-v1-4-f91e4d7962de@microsoft.com>
References: <20261212-net-mctp-i3c-v1-0-f91e4d7962de@microsoft.com>
In-Reply-To: <20261212-net-mctp-i3c-v1-0-f91e4d7962de@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Frank Li <Frank.Li@nxp.com>, Leo Yang <leo.yang.sy0@gmail.com>, 
 linux-i3c@lists.infradead.org, Felix Marti <felixmarti@microsoft.com>, 
 Simon Horman <horms@kernel.org>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067957; l=2548;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=QAdSgFO/9YY7ZkmVevDLTp8wfrUHaPuaUwmemHm3EzM=;
 b=mF7SRBQf5fi4eNLS8ZMv8isXcx5c/rjo6lx2LrJtMWlKOvS35f2cPE3BI/4DMUzGS9MIwQziM
 gGXHagl3wB9D22O5QW5/l8lERCNeYve9mTpUoODWlL04GQ3gDAhjfYI
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In mctp_i3c_bus_add(), if mctp_register_netdev() fails before
register_netdevice() reaches ndo_uninit (for example in mctp_add_dev()
or when register_netdevice() fails an early name collision check with
-EEXIST), jumping directly to err_free_netdev frees ndev while
mbus->tx_thread is still running and mbus->list remains linked on the
global busdevs list.

Make mctp_i3c_bus_free() idempotent (mbus->tx_thread is already cleared
after kthread_stop(), clear mbus->tx_skb, and use list_del_init() on
mbus->list) so err_free_uninit can safely clean up whether or not
ndo_uninit already ran.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5). Compile-tested (W=1) and tested
against net/mctp KUnit tests (CONFIG_MCTP_TEST=y) on net/main, and
reproduced on an unpatched baseline and verified on an integration
kernel under 2-SMP qemu-system-arm (-M ast2600-evb,
CONFIG_PROVE_LOCKING=y; no physical I3C hardware attached) using a
loadable mock i3c_master_controller module that pre-registers a dummy
netdev named mctpi3c0 before i3c_master_register() and then calls
i3c_master_unregister() (panicking in mctp_i3c_notifier_call() ->
free_netdev() on the unpatched baseline).

Fixes: c8755b29b58e ("mctp i3c: MCTP I3C driver")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i3c.c | 11 +++++------
 1 file changed, 5 insertions(+), 6 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index fe4100e4cf09..1beb018fa069 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -505,7 +505,8 @@ __must_hold(&busdevs_lock)
 	mutex_unlock(&mbus->devs_lock);
 
 	kfree_skb(mbus->tx_skb);
-	list_del(&mbus->list);
+	mbus->tx_skb = NULL;
+	list_del_init(&mbus->list);
 }
 
 static void mctp_i3c_ndo_uninit(struct net_device *ndev)
@@ -638,17 +639,15 @@ __must_hold(&busdevs_lock)
 	rc = mctp_register_netdev(ndev, NULL, MCTP_PHYS_BINDING_I3C);
 	if (rc < 0) {
 		dev_warn(&ndev->dev, "netdev register failed: %d\n", rc);
-		goto err_free_netdev;
+		goto err_free_uninit;
 	}
 	return mbus;
 
 err_free_uninit:
-	/* uninit will not get called if a netdev has not been registered,
-	 * so we perform the same mbus cleanup manually.
+	/* uninit may not have run if registration failed early;
+	 * mctp_i3c_bus_free() is idempotent.
 	 */
 	mctp_i3c_bus_free(mbus);
-
-err_free_netdev:
 	free_netdev(ndev);
 
 err:

-- 
Git-157)

