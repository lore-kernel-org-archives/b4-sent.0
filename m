From: Felix Marti <felixmarti@microsoft.com>
Date: Sun, 13 Dec 2026 13:20:55 +0100
Subject: [PATCH net-next v2 1/2] net: mctp: clean up mctp_dev when
 register_netdevice() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-net-mctp-core-v2-1-227981335444@microsoft.com>
References: <20261213-net-mctp-core-v2-0-227981335444@microsoft.com>
In-Reply-To: <20261213-net-mctp-core-v2-0-227981335444@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Andrew Stellman <bugs@stellman-greene.com>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164456; l=2251;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=djCNpimGfEVwdV9tBctIiVcVvFxiqlgQVLVq0F8n1/Y=;
 b=QHF2xUX/VwJqMzfK/wFAO1BpsZu5+uSoChJ46WJtpx2xwBdSLEqM4+ElG273kUJBSrkXEppI0
 DrkIHvjublsBSoCtBN17fsmMtObBg4bA326H5ccM6I1PePWTFL1DYI4
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_register_netdevice() calls mctp_add_dev() before
register_netdevice(). mctp_add_dev() allocates the struct mctp_dev,
takes a reference on the netdev and publishes dev->mctp_ptr. That state
is normally released by mctp_unregister() from the NETDEV_UNREGISTER
notifier.

register_netdevice() only sends NETDEV_UNREGISTER on failure when a
NETDEV_REGISTER notifier fails. Earlier failures, such as -EEXIST from
dev_get_valid_name(), return without it. The caller then frees the
netdev, leaking the mctp_dev and its netdev reference.

The I2C, I3C and serial drivers pass a fixed name: the I2C and I3C
drivers format it from the adapter or bus number, and the serial driver
from an allocated index. Registration therefore fails with -EEXIST when
another netdev already has that name, for example after a rename.

Call mctp_unregister() when register_netdevice() fails. It does
nothing if the notifier path has already cleared dev->mctp_ptr.

Found by an AI-assisted code audit (GitHub Copilot), which also drafted
the fix; Sashiko had already reported the same leak (Link below). The
KUnit test in the next patch passes with this change. Without it, the
test finds dev->mctp_ptr still set and the netdev refcount at 2 instead
of 1.

Fixes: 67737c457281 ("mctp: Pass flow data & flow release events to drivers")
Link: https://lore.kernel.org/r/179542769062.3135.9147379725438179456@kernel.org/
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/device.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/net/mctp/device.c b/net/mctp/device.c
index 9f76ff092559..27067c490a56 100644
--- a/net/mctp/device.c
+++ b/net/mctp/device.c
@@ -480,6 +480,7 @@ static int mctp_register_netdevice(struct net_device *dev,
 				   enum mctp_phys_binding binding)
 {
 	struct mctp_dev *mdev;
+	int rc;
 
 	mdev = mctp_add_dev(dev);
 	if (IS_ERR(mdev))
@@ -488,7 +489,11 @@ static int mctp_register_netdevice(struct net_device *dev,
 	mdev->ops = ops;
 	mdev->binding = binding;
 
-	return register_netdevice(dev);
+	rc = register_netdevice(dev);
+	if (rc)
+		mctp_unregister(dev);
+
+	return rc;
 }
 
 int mctp_register_netdev(struct net_device *dev,

-- 
Git-157)

