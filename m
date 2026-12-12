From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:28 +0100
Subject: [PATCH net 3/4] net: mctp: clean up mctp_dev when
 register_netdevice() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-core-v1-3-3c9878fbb4fd@microsoft.com>
References: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
In-Reply-To: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067948; l=1978;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=kCgjT6wmq4Jmsl8zquaBiaFOEDh+5pQXvIbk4ysrrUY=;
 b=1vYOhS0MBpyHnRnmQQyChmwfG5+Y2rdmSCjhPRd2z7vAnKjGW0WOyfaohOLkhOxLtrYfYKL/K
 VV6Z76VOq3CBSUTtSbd3trFIfxkubXJgs7Vk20bqV2PYTKnFUD7QNsX
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_register_netdevice() calls mctp_add_dev(dev), allocating struct
mctp_dev, taking a netdev reference via dev_hold(dev), and publishing
dev->mctp_ptr before calling register_netdevice(dev). If
register_netdevice(dev) fails before NETDEV_REGISTER notifiers run (for
example with -EEXIST in dev_get_valid_name()), NETDEV_UNREGISTER is
never dispatched, leaking struct mctp_dev and leaving dev->mctp_ptr and
its extra netdev reference behind when the caller frees dev.

Call the idempotent mctp_unregister(dev) helper whenever
register_netdevice(dev) returns an error.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) while testing mctp_register_netdev()
failure handling. Validated on net/main with the in-tree KUnit test in
the next commit (all net/mctp KUnit tests passing under ARCH=um
CONFIG_KASAN=y and ARCH=arm CONFIG_PROVE_LOCKING=y; reverting this fix
under ARCH=um leaves dev->mctp_ptr non-NULL and netdev_refcnt_read(dev)
at 2 instead of its initial 1).

Fixes: 67737c457281 ("mctp: Pass flow data & flow release events to drivers")
Cc: stable@vger.kernel.org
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

