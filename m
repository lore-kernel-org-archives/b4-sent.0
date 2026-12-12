From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:36 +0100
Subject: [PATCH net 2/4] net: mctp: i3c: release mi->lock before draining
 IBIs on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i3c-v1-2-f91e4d7962de@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067956; l=2965;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=D8pY+SKMRsxSdyeMV5dmDPPuSmmZm+T9sIQOEnB5T4E=;
 b=J/DT7YCR+hOuVYLzQ0Sku/I43UKhPF6q1qsIC33KppDa+UyELpqHLKwCfu52S5DLxAJyZB8UT
 IpYVdhKzj0rCIxggS3k0oKc+LaSesz6JNELYKAjevXEMsnmOfu1XYNt
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 2d2d4f60ed26 ("mctp i3c: fix MCTP I3C driver multi-thread issue")
added mutex_lock(&mi->lock) in mctp_i3c_read(), which runs on the
per-device IBI workqueue. During device or bus removal,
mctp_i3c_remove_device() acquires mi->lock first and holds it across
i3c_device_disable_ibi() and i3c_device_free_ibi(), which flush and
destroy that same IBI workqueue. If an IBI arrives before IBIs are
disabled, mctp_i3c_read() blocks on mi->lock while
mctp_i3c_remove_device() waits for mctp_i3c_read() to finish, causing an
AB-BA deadlock.

Because the caller of mctp_i3c_remove_device() holds mbus->devs_lock,
unlink mi->list first so mctp_i3c_lookup() can no longer find mi,
acquire and release mi->lock to wait for any already-running
mctp_i3c_xmit() transfer to complete, and then call
i3c_device_disable_ibi() and i3c_device_free_ibi() without holding
mi->lock while preserving mi->lock serialization in mctp_i3c_read().

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) during OpenBMC AST2600 MCTP-over-I3C
teardown debugging; this driver-side AB-BA window was not isolated
standalone prior to the companion I3C core workqueue-drain fix, and the
patch was compile-tested (W=1) and tested against net/mctp KUnit tests
(CONFIG_MCTP_TEST=y) on net/main and regression-tested on an integration
kernel under 2-SMP qemu-system-arm (-M ast2600-evb,
CONFIG_PROVE_LOCKING=y; no physical I3C hardware attached) using a
loadable mock i3c_master_controller module queuing IBIs concurrently
with i3c_master_unregister().

Fixes: 2d2d4f60ed26 ("mctp i3c: fix MCTP I3C driver multi-thread issue")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i3c.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index a82baa4315b6..5334b79320af 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -316,8 +316,15 @@ static void mctp_i3c_remove_device(struct mctp_i3c_bus *mbus,
 				   struct mctp_i3c_device *mi)
 __must_hold(&mbus->devs_lock)
 {
-	/* Ensure the tx thread isn't using the device */
+	/* Unlink under mbus->devs_lock first so mctp_i3c_lookup() cannot
+	 * acquire a new reference, then wait for any in-flight tx_thread
+	 * user and release mi->lock before draining IBIs (mctp_i3c_read()
+	 * acquires mi->lock on the ordered IBI workqueue).
+	 */
+	list_del(&mi->list);
+
 	mutex_lock(&mi->lock);
+	mutex_unlock(&mi->lock);
 
 	/* Counterpart of mctp_i3c_setup */
 	i3c_device_disable_ibi(mi->i3c);
@@ -325,10 +332,6 @@ __must_hold(&mbus->devs_lock)
 
 	/* Counterpart of mctp_i3c_add_device */
 	i3cdev_set_drvdata(mi->i3c, NULL);
-	list_del(&mi->list);
-
-	/* Safe to unlock after removing from the list */
-	mutex_unlock(&mi->lock);
 	kfree(mi);
 }
 

-- 
Git-157)

