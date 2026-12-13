From: Felix Marti <felixmarti@microsoft.com>
Date: Sun, 13 Dec 2026 13:20:56 +0100
Subject: [PATCH net-next v2 2/2] net: mctp: test: add KUnit test for
 mctp_register_netdevice() rollback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-net-mctp-core-v2-2-227981335444@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164456; l=3609;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=4YPfzkJO11MvAn750XW+RZNBJGpQBDpTLbJ98eKl9q4=;
 b=t5ahDf0JIfX2krgXaC97Gozem1gRBeGrDmpxoboTxcWb6J0Lnlha9k3k368g4e5S0Q1V021OC
 IVm9K5YzVIhB+9cFi5TWm1UjuFNAt9NQ+WKXh1OsiZVbwQV3RIge5kh
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an mctp-device KUnit suite, built into device.c in the same way as
the route and socket tests, so that it can call
mctp_register_netdevice() and mctp_unregister() directly.

The test gives a new MCTP netdev the name of the init_net loopback
device. register_netdevice() then fails with -EEXIST before the
NETDEV_REGISTER notifiers run, and the test checks that dev->mctp_ptr
has been cleared and that the netdev reference taken by mctp_add_dev()
has been dropped. RTNL is held from copying the name through to
registration, so the name cannot change in between, and loopback
cannot move to another namespace.

After the checks the test calls mctp_unregister(). That does nothing if
the rollback worked; otherwise it releases the leftover state so that
free_netdev() is safe. If registration unexpectedly succeeds, the test
unregisters the device before freeing it.

The test was drafted with GitHub Copilot and reviewed by me.

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/device.c           |  4 +++
 net/mctp/test/device-test.c | 67 +++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 71 insertions(+)

diff --git a/net/mctp/device.c b/net/mctp/device.c
index 27067c490a56..9e45621e1a55 100644
--- a/net/mctp/device.c
+++ b/net/mctp/device.c
@@ -567,3 +567,7 @@ void __exit mctp_device_exit(void)
 	rtnl_af_unregister(&mctp_af_ops);
 	unregister_netdevice_notifier(&mctp_dev_nb);
 }
+
+#if IS_ENABLED(CONFIG_MCTP_TEST)
+#include "test/device-test.c"
+#endif
diff --git a/net/mctp/test/device-test.c b/net/mctp/test/device-test.c
new file mode 100644
index 000000000000..48d5b50afe56
--- /dev/null
+++ b/net/mctp/test/device-test.c
@@ -0,0 +1,67 @@
+// SPDX-License-Identifier: GPL-2.0
+
+#include <kunit/test.h>
+
+#include "utils.h"
+
+static netdev_tx_t mctp_test_dup_start_xmit(struct sk_buff *skb,
+					    struct net_device *ndev)
+{
+	kfree_skb(skb);
+	return NETDEV_TX_OK;
+}
+
+static const struct net_device_ops mctp_test_dup_netdev_ops = {
+	.ndo_start_xmit = mctp_test_dup_start_xmit,
+};
+
+static void mctp_test_dup_setup(struct net_device *ndev)
+{
+	ndev->type = ARPHRD_MCTP;
+	ndev->mtu = MCTP_DEV_TEST_MTU;
+	ndev->netdev_ops = &mctp_test_dup_netdev_ops;
+}
+
+/* Registering a duplicate name fails in register_netdevice() before the
+ * NETDEV_REGISTER notifiers run, so mctp_register_netdevice() has to undo
+ * mctp_add_dev() itself.
+ */
+static void mctp_test_register_dup_name(struct kunit *test)
+{
+	struct net_device *dup;
+	int init_refs, rc;
+
+	dup = alloc_netdev(0, "mctpdup", NET_NAME_PREDICTABLE,
+			   mctp_test_dup_setup);
+	KUNIT_ASSERT_NOT_NULL(test, dup);
+	init_refs = netdev_refcnt_read(dup);
+
+	/* RTNL stops a rename, and loopback cannot leave init_net */
+	rtnl_lock();
+	netdev_copy_name(init_net.loopback_dev, dup->name);
+	rc = mctp_register_netdevice(dup, NULL, MCTP_PHYS_BINDING_SMBUS);
+	KUNIT_EXPECT_EQ(test, rc, -EEXIST);
+	if (rc) {
+		KUNIT_EXPECT_NULL(test, rcu_access_pointer(dup->mctp_ptr));
+		KUNIT_EXPECT_EQ(test, netdev_refcnt_read(dup), init_refs);
+		/* Releases anything left behind if the rollback is missing */
+		mctp_unregister(dup);
+	} else {
+		unregister_netdevice(dup);
+	}
+	rtnl_unlock();
+
+	free_netdev(dup);
+}
+
+static struct kunit_case mctp_test_cases[] = {
+	KUNIT_CASE(mctp_test_register_dup_name),
+	{}
+};
+
+static struct kunit_suite mctp_test_suite = {
+	.name = "mctp-device",
+	.test_cases = mctp_test_cases,
+};
+
+kunit_test_suite(mctp_test_suite);

-- 
Git-157)

