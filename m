From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:37 +0100
Subject: [PATCH net 3/4] net: mctp: i3c: serialize mctp_i3c_remove()
 against bus removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-i3c-v1-3-f91e4d7962de@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067956; l=2404;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=2hVRBMZwVxJCHn1Y83EykDrGQG3INpWuVZSMbXAPar4=;
 b=ciYsOWc085TBQ1K4gDSfJkWod/VYkyj/WB9Nz1JF8YGQPamBuqb68wb7kz6v0JPyD1sgJH9o+
 Z+l7u//WAAIBzomQSheSmCdTtGh4P6M83hnrnB3KWejBFvOu6Ol+hJd
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_i3c_remove() reads i3cdev_get_drvdata(i3c) before acquiring
busdevs_lock. A concurrent I3C_NOTIFY_BUS_REMOVE running under
busdevs_lock can call mctp_i3c_remove_device() and kfree(mi) after
mctp_i3c_remove() observed a non-NULL pointer, causing a use-after-free
when mctp_i3c_remove() subsequently dereferences mi->mbus and mi.

Acquire busdevs_lock before reading i3cdev_get_drvdata(i3c) so a
concurrent bus removal either completes first (clearing drvdata to NULL)
or waits until device removal finishes.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5); this narrow race window was not
triggered directly, and the patch was compile-tested (W=1) and tested
against net/mctp KUnit tests (CONFIG_MCTP_TEST=y) on net/main and
regression-tested on an integration kernel across repeated mock I3C
bus/device registration and unregistration cycles under 2-SMP
qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical I3C
hardware attached).

Fixes: c8755b29b58e ("mctp i3c: MCTP I3C driver")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/net/mctp/mctp-i3c.c | 22 +++++++++++-----------
 1 file changed, 11 insertions(+), 11 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index 5334b79320af..fe4100e4cf09 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -337,20 +337,20 @@ __must_hold(&mbus->devs_lock)
 
 static void mctp_i3c_remove(struct i3c_device *i3c)
 {
-	struct mctp_i3c_device *mi = i3cdev_get_drvdata(i3c);
-	struct mctp_i3c_bus *mbus;
+	struct mctp_i3c_device *mi;
 
-	/* We my have received a Bus Remove notify prior to device remove,
-	 * so mi will already be removed.
+	/* Read drvdata under busdevs_lock so a concurrent I3C_NOTIFY_BUS_REMOVE
+	 * cannot free mi between the NULL check and mctp_i3c_remove_device().
 	 */
-	if (!mi)
-		return;
-
-	mbus = mi->mbus;
 	mutex_lock(&busdevs_lock);
-	mutex_lock(&mbus->devs_lock);
-	mctp_i3c_remove_device(mbus, mi);
-	mutex_unlock(&mbus->devs_lock);
+	mi = i3cdev_get_drvdata(i3c);
+	if (mi) {
+		struct mctp_i3c_bus *mbus = mi->mbus;
+
+		mutex_lock(&mbus->devs_lock);
+		mctp_i3c_remove_device(mbus, mi);
+		mutex_unlock(&mbus->devs_lock);
+	}
 	mutex_unlock(&busdevs_lock);
 }
 

-- 
Git-157)

