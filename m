From: Felix Marti <felixmarti@microsoft.com>
Date: Mon, 14 Dec 2026 22:56:21 +0100
Subject: [PATCH net-next v3 1/3] net: mctp: i3c: read drvdata under
 busdevs_lock in mctp_i3c_remove()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-net-mctp-i3c-v3-1-1a2e037c7a35@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797285383; l=2338;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=7jvEV3/aDd7Cn9AX3tHd1jsGfwnw961RwDB0e94v6yE=;
 b=4jK5t54IjRGK2XTVidygZQNhlEi5o88rP4QQ6Rxx5IJJHEZp1NDDUy/DB8bNGGLplcgIkQFEp
 OuVXW7PWtOcAwDHWeetyE+zw4X4vygA+gBTyVyZjIhLU7RdNdkX6EEN
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_i3c_remove() reads the drvdata before taking busdevs_lock. An
I3C_NOTIFY_BUS_REMOVE for the same bus also removes the device, under
busdevs_lock: mctp_i3c_remove_device() clears the drvdata and frees mi.
If that runs between the read and mutex_lock(), mctp_i3c_remove() uses
the freed mi.

The I3C core sends the bus remove notify before it unregisters the
devices, from the same thread, so the two only overlap when the driver
is unbound from the device at the same time. One example is unloading
mctp-i3c: i3c_driver_unregister() runs mctp_i3c_remove() while the bus
notifier is still registered, so the controller can be removed
concurrently.

Read the drvdata after taking busdevs_lock. The notify path clears it
under the same lock, so it is either still valid or already NULL.

A GitHub Copilot audit identified the race. The locking was checked by
inspection and the fix was compile-tested with W=1; the concurrent
unbind was not reproduced or tested on hardware.

Fixes: c8755b29b58e ("mctp i3c: MCTP I3C driver")
Reviewed-by: Matt Johnston <matt@codeconstruct.com.au>
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Notes: the audit that found this was AI-assisted (GitHub Copilot),
and Copilot also drafted the fix. I checked the ordering by reading the
code and compile-tested the change with W=1 using GCC and Clang.
---
 drivers/net/mctp/mctp-i3c.c | 13 ++++++-------
 1 file changed, 6 insertions(+), 7 deletions(-)

diff --git a/drivers/net/mctp/mctp-i3c.c b/drivers/net/mctp/mctp-i3c.c
index 978238434c0d..f21ef8d82c30 100644
--- a/drivers/net/mctp/mctp-i3c.c
+++ b/drivers/net/mctp/mctp-i3c.c
@@ -332,16 +332,15 @@ __must_hold(&busdevs_lock)
 
 static void mctp_i3c_remove(struct i3c_device *i3c)
 {
-	struct mctp_i3c_device *mi = i3cdev_get_drvdata(i3c);
+	struct mctp_i3c_device *mi;
 
-	/* We my have received a Bus Remove notify prior to device remove,
-	 * so mi will already be removed.
+	/* A Bus Remove notify may have already removed and freed mi. Read
+	 * drvdata under busdevs_lock so that cannot happen after the check.
 	 */
-	if (!mi)
-		return;
-
 	mutex_lock(&busdevs_lock);
-	mctp_i3c_remove_device(mi);
+	mi = i3cdev_get_drvdata(i3c);
+	if (mi)
+		mctp_i3c_remove_device(mi);
 	mutex_unlock(&busdevs_lock);
 }
 

-- 
Git-157)

