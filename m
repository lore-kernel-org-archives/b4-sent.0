MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-flower-indev2-v1-1-496d534e6161@certik.com>
X-B4-Tracking: v=1; b=H4sIAJiNFWsC/yWMWwrCMBREt1Lut4E0YCVuRfzIY2IjJZHctAqle
 zfRz3OYOTsxSgTTddipYIscc2owngZys0kPiOgbk5JqGpWcRFjyG0XE5LEpoWGN1DpAX87UPq+
 CED+/3o0SKt3/klf7hKu91GfWMIQtJrm5K0byNedFdE/H8QVPBfJjlgAAAA==
X-Change-ID: 20261206-flower-indev2-9eba099fe975
From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 05 Dec 2026 20:58:12 +0000
Subject: [PATCH net] net/sched: protect indev name lookup with RCU
To: netdev@vger.kernel.org
Cc: jhs@mojatatu.com, jiri@resnulli.us, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, vladbu@mellanox.com, sbrivio@redhat.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796574616; l=2513;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=a2dktx1OFXZD4oiedhYVmUnjhwvoh8Sbukxk+uy+0fw=;
 b=FuUva03bW0vFcC1mNxUTKTB6AVz+3rG+4sDJ1oWcYlbfmLSogSunf6PbtPuiUdrCv6TMIXO3h
 LwyQ9ANMpkjBCYRudxXtaZ2Rrb1Jqzwkar9yHnuzSrUReAXQN53q00X
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Flower filter changes can run without RTNL. tcf_change_indev() calls
__dev_get_by_name(), which walks the netdevice name hash without RCU.
Concurrent alternate-name removal can free a hash node while the lookup
still follows it. An unprivileged user can trigger this from a user and
network namespace and crash the kernel with a general protection fault.

Look up the device under RCU and copy its ifindex before leaving the
read-side critical section. The fw and u32 callers can also use the
RCU-protected lookup while they hold RTNL.

A reproducer is available on request.

Fixes: 92149190067d ("net: sched: flower: set unlocked flag for flower proto ops")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Tested with x86_64 defconfig plus tc-testing options:
  W=1 builds of cls_flower.o, cls_fw.o and cls_u32.o had no warnings
  on base or patched kernels.
  A 60-second, four-vCPU KVM race with preempt=full and
  slub_debug=FZPU faulted twice in __dev_get_by_name() on base; the
  patched guest completed without an Oops.
  The same race with generic KASAN reported slab-use-after-free in
  netdev_name_node_lookup() on base; patched completed without a
  KASAN report. The trigger ran as outer uid 1000 via unshare -Urn.
  Matched tdc results: flower 4/0/0 pass/fail/skip; fw 60/1/1;
  u32 6/6/6 on both images. The fw and u32 failures are shared.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis and the patch
before signing off.

 include/net/pkt_cls.h | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/include/net/pkt_cls.h b/include/net/pkt_cls.h
index 9382405b2..03f8262d1 100644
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
-- 
2.43.0

