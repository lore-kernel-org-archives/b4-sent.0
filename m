MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-sched-flower-indev-v2c-v2-1-8ca0f8d95d1d@certik.com>
X-B4-Tracking: v=1; b=H4sIAHAkGmsC/yWMywrCMBBFf6XM2oF2ikH9FXGRx8RESiKZGoXSf
 zfR5TncezYQLpEFLsMGhWuUmFMDOgxgg053xugaA42kJppGFBvYoV/ymwvG5LhiJYvzWZnjSVl
 PeoZ2fhb28fMLXyHxCre/lJd5sF17ss+MFkZTdLKhK+Hk1pwX7B72/QudYQ3GnwAAAA==
X-Change-ID: 20261210-sched-flower-indev-v2c-396b586cf2a3
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 09 Dec 2026 14:13:33 +0000
Subject: [PATCH net v2] net/sched: protect indev name lookup with RCU
To: netdev@vger.kernel.org
Cc: jhs@mojatatu.com, jiri@resnulli.us, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, vladbu@mellanox.com, sbrivio@redhat.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796875376; l=5126;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Gua8mb0wsnF0Hb+x05s7YS9dTwQsiTk2L2EtmJbmcsA=;
 b=CMZbOkfR1amQZKmdQK6Bd39rxd4RQi5jdNGCOF02M7537vctG6KTbftO8U6g2Ku4beqr2J1uP
 jE0uMNtOQDaCElWA/j+iXZayMQL6OOwYNV65qRwxNSLxdcJ6OCjFQVz
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Flower filter changes can run without RTNL. tcf_change_indev() calls
__dev_get_by_name(), which walks the netdevice name hash without RCU.
Concurrent alternate-name removal can free a hash node while the lookup
still follows it. An unprivileged user can trigger this from a user and
network namespace and crash the kernel with a general protection fault.

Flower chain template notifications can also run without RTNL. Their
dump path calls fl_dump_key(), which uses __dev_get_by_index() and then
copies the device name without RCU protection. Concurrent device
unregistration can free a device while that path walks the index hash
or copies its name. A concurrent rename can also change dev->name in
place while the dump copies it, even when RCU keeps the device alive.

Look up the input device under RCU and copy its ifindex before leaving
the read-side critical section. The fw and u32 callers can also use
the RCU-protected lookup while they hold RTNL. In fl_dump_key(), look
up the device by index under RCU, snapshot its name with
netdev_copy_name() under the rename seqlock, and put that copy into the
netlink message before leaving the read-side critical section. Export
netdev_copy_name() so cls_flower also links when built as a module.

A reproducer is available on request.

Fixes: 92149190067d ("net: sched: flower: set unlocked flag for flower proto ops")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Protect the reverse lookup in fl_dump_key(), addressing Sashiko's
  template-notification finding.
- Snapshot the name with netdev_copy_name(), so a concurrent rename
  cannot tear the dumped name.
- Describe both unlocked paths and the rename race in the commit
  message.
- Export netdev_copy_name() for modular flower. net-next already has
  the same export line from commit ef7b12deec78 ("tap: do not hold RTNL
  in open(), release() and queue ioctls").
- v1: https://lore.kernel.org/r/20261206-flower-indev2-v1-1-496d534e6161@certik.com

Tested on net 39938b43216:
- W=1 x86_64 builds of dev.o, cls_flower.o, cls_fw.o and cls_u32.o
  had zero warnings on base and v2. With CONFIG_NET_CLS_FLOWER=m,
  cls_flower.ko linked on x86_64 and i386 with zero W=1 warnings.
  Strict source-diff checkpatch passed.
- The original base race faulted twice in __dev_get_by_name(); final
  v2 completed 60 seconds without a fault.
- Template dump/device replacement ran 30 seconds on both kernels
  without a fault. Rename stress completed 10,345 changes and 23,849
  dumps on base, and 10,276 changes and 24,040 dumps on v2; neither
  finite run observed a torn name.
- Flower tdc: 4/4 passed on both. Both images booted and shut down in
  KVM.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 include/net/pkt_cls.h  | 10 +++++++---
 net/core/dev.c         |  1 +
 net/sched/cls_flower.c | 12 ++++++++++--
 3 files changed, 18 insertions(+), 5 deletions(-)

diff --git a/include/net/pkt_cls.h b/include/net/pkt_cls.h
index 9382405b2ba..03f8262d1b1 100644
--- a/include/net/pkt_cls.h
+++ b/include/net/pkt_cls.h
@@ -568,19 +568,23 @@ tcf_change_indev(struct net *net, struct nlattr *indev_tlv,
 {
 	char indev[IFNAMSIZ];
 	struct net_device *dev;
+	int ifindex;
 
 	if (nla_strscpy(indev, indev_tlv, IFNAMSIZ) < 0) {
 		NL_SET_ERR_MSG_ATTR(extack, indev_tlv,
 				    "Interface name too long");
 		return -EINVAL;
 	}
-	dev = __dev_get_by_name(net, indev);
-	if (!dev) {
+	rcu_read_lock();
+	dev = dev_get_by_name_rcu(net, indev);
+	ifindex = dev ? dev->ifindex : -ENODEV;
+	rcu_read_unlock();
+	if (ifindex < 0) {
 		NL_SET_ERR_MSG_ATTR(extack, indev_tlv,
 				    "Network device not found");
 		return -ENODEV;
 	}
-	return dev->ifindex;
+	return ifindex;
 }
 
 static inline bool
diff --git a/net/core/dev.c b/net/core/dev.c
index 4697b8197b4..fc8b79d604c 100644
--- a/net/core/dev.c
+++ b/net/core/dev.c
@@ -1244,6 +1244,7 @@ void netdev_copy_name(struct net_device *dev, char *name)
 		strscpy(name, dev->name, IFNAMSIZ);
 	} while (read_seqretry(&netdev_rename_lock, seq));
 }
+EXPORT_SYMBOL_GPL(netdev_copy_name);
 
 /**
  *	netdev_get_name - get a netdevice name, knowing its ifindex.
diff --git a/net/sched/cls_flower.c b/net/sched/cls_flower.c
index 23eba4a00a9..7b5a14cbddf 100644
--- a/net/sched/cls_flower.c
+++ b/net/sched/cls_flower.c
@@ -3477,9 +3477,17 @@ static int fl_dump_key(struct sk_buff *skb, struct net *net,
 {
 	if (mask->meta.ingress_ifindex) {
 		struct net_device *dev;
+		char name[IFNAMSIZ];
+		int err = 0;
 
-		dev = __dev_get_by_index(net, key->meta.ingress_ifindex);
-		if (dev && nla_put_string(skb, TCA_FLOWER_INDEV, dev->name))
+		rcu_read_lock();
+		dev = dev_get_by_index_rcu(net, key->meta.ingress_ifindex);
+		if (dev) {
+			netdev_copy_name(dev, name);
+			err = nla_put_string(skb, TCA_FLOWER_INDEV, name);
+		}
+		rcu_read_unlock();
+		if (err)
 			goto nla_put_failure;
 	}
 
-- 
2.43.0
