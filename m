From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:33:10 +0100
Subject: [PATCH net 1/3] net: mctp: i2c: release held bus lock from
 tx_thread on teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i2c-v1-1-2519d7c1b93d@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067992; l=2642;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=LQSSIIMUIxofeGAIWN+dDhc83VgxrL/ny3Z3BuGnS2g=;
 b=QyvzuMfgqIfUsOZUgQG5PwrTqbZwCzPRlpEraiPKogZeV85iVizwbFmkhMbuGlCkH0wKbLLDr
 ch72ylO9VQxCA2ueNox60sUbtE8b7sSHFFytxtFQeaPtHWKtGofBGRx
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_i2c_xmit() acquires the adapter/mux lock via i2c_lock_bus() from
mctp_i2c_tx_thread(), which is backed by an rt_mutex in i2c_adapter and
i2c_mux_lock_bus(). When an interface is unregistered while a
multi-packet MCTP flow is still active, mctp_i2c_unregister() stops
tx_thread and mctp_i2c_midev_free() calls mctp_i2c_unlock_reset() ->
i2c_unlock_bus() from the unregistering task rather than tx_thread,
leaving tx_thread exiting with a held lock and unlocking an rt_mutex
from a non-owner task.

Invoke mctp_i2c_unlock_reset(midev) at the end of mctp_i2c_tx_thread()
before the kthread exits so the owning task releases any held I2C bus
lock, and assert WARN_ON_ONCE(midev->i2c_lock_count) under midev->lock
after stopping tx_thread in mctp_i2c_midev_free().

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) while auditing MCTP I2C flow locking.
Compile-tested (W=1) and tested against net/mctp KUnit tests
(CONFIG_MCTP_TEST=y) on net/main, and reproduced on an unpatched
baseline and verified on an integration kernel under 2-SMP
qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical
MCTP-over-I2C endpoint hardware attached) using a loadable test module
queuing a SOM-only SKB with an active SKB_EXT_MCTP flow key onto mctpi2c
before calling i2c_unregister_device() (emitting lockdep "WARNING:
mctpi2c16/tx/86 still has locks held!" on the unpatched baseline).

Fixes: f5b8abf9fc3d ("mctp i2c: MCTP I2C binding driver")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i2c.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/net/mctp/mctp-i2c.c b/drivers/net/mctp/mctp-i2c.c
index b02476d338bb..023e2f103b8e 100644
--- a/drivers/net/mctp/mctp-i2c.c
+++ b/drivers/net/mctp/mctp-i2c.c
@@ -651,6 +651,12 @@ static int mctp_i2c_tx_thread(void *data)
 		}
 	}
 
+	/* Release any flow-held I2C bus/mux rt_mutex from tx_thread itself
+	 * before exiting so mctp_i2c_midev_free() does not unlock from a
+	 * non-owner task.
+	 */
+	mctp_i2c_unlock_reset(midev);
+
 	return 0;
 }
 
@@ -793,8 +799,9 @@ static void mctp_i2c_midev_free(struct mctp_i2c_dev *midev)
 		midev->tx_thread = NULL;
 	}
 
-	/* Unconditionally unlock on close */
-	mctp_i2c_unlock_reset(midev);
+	spin_lock_irqsave(&midev->lock, flags);
+	WARN_ON_ONCE(midev->i2c_lock_count);
+	spin_unlock_irqrestore(&midev->lock, flags);
 
 	/* Remove the netdev from the parent i2c client. */
 	spin_lock_irqsave(&mcli->sel_lock, flags);

-- 
Git-157)

