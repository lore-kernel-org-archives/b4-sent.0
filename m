From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 22 Dec 2026 19:59:57 +0000
Subject: [PATCH RFC net-next v3] vsockmon: require CAP_NET_ADMIN in the
 initial user namespace
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-vsockmon-init-cap-v3-1-528f5f7a6bc2@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32OsQ6CMBiEX8V0toRWQHAyMfEBXI1DKacWY0vaU
 iGEdxdwcTCO999/391AHKyCI7vVQCyCcsroSWzWKyLvQt9AVTVpwmOeMR4XNDgjH0+jqdLKUyk
 aupUQFQpkRVqRKddYXFW3MM/kdDzMNw1PNTpPLp8H15Y1pJ/Js31XzhvbLysCW4J/CgOjjCY83
 TKgRJ4k+1o84Zx49bCRNFH7WHoC/yKx+BeJT6ScX6VAkueixC/SOI5vybgy/icBAAA=
X-Change-ID: 20261209-vsockmon-init-cap-7ceade9e695d
To: Stefano Garzarella <sgarzare@osdev.it>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, Simon Horman <horms@kernel.org>, 
 Stefan Hajnoczi <stefanha@redhat.com>, virtualization@lists.linux.dev, 
 kvm@vger.kernel.org, netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797969597; l=5060;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=XuqYRebZfEaDheia3TOsb18AwI1MGG9QfyjENCs5H/g=;
 b=5R6Y8Db4sbALYmTCzTJ2M1+K4Xaau9gsdQGDtECH+FEdSFqsU8TJKaSjGc4Ksbbf8tty2/sYN
 dEYXSXAf0DzBK/LEKQUV6NqrEbSPRXEF7FEjUuVWaCABpeFcknOm6Wn
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vsock taps copy every packet the virtio, vhost and loopback transports
send or receive to the vsockmon devices of every namespace that can reach
it, which by default is every namespace. Creating a vsockmon only needs
CAP_NET_ADMIN in the caller's network namespace, which RTM_NEWLINK checks
against the namespace's owning user namespace. Any user gets that by
creating a user namespace, so an unprivileged user can capture vsock
traffic, payload included: host agents talking to guests over vhost-vsock,
a guest's channel to its host, and other users' loopback streams.

This predates vsock namespace support. Taps were global before it, and
creating the device never required more than namespace-local
CAP_NET_ADMIN, so the check that "CAP_NET_ADMIN is needed to sniff"
appeared to give has not held since vsockmon was added.

Commit 2388bb763e32 ("vsock: only deliver taps to namespaces that can
reach the device") filters taps by vsock namespace mode, which protects
local-mode namespaces. A new namespace is in global mode unless an
administrator opts in to local mode, and global namespaces reach each
other, so the default configuration stays open after that commit.

Require CAP_NET_ADMIN in the initial user namespace to create a vsockmon.

The only behaviour change is for a vsockmon created from a non-initial
user namespace, which now fails with an extack message. Root in the
initial user namespace, including privileged containers that share it,
is unaffected.

This issue was found and the fix written with AI assistance.

Fixes: 0b2e66448ba2 ("VSOCK: Add vsockmon device")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Notes for reviewers (not for the commit):
- RFC only because net-next is closed for the merge window. I will
  repost it as PATCH net-next when net-next reopens. The code is final
  unless review changes it.
- v3 addresses Jakub's review of v2: the netns_immutable flag is gone
  (with the capable() check, only root can create a vsockmon, and where
  root moves it is root's call), and the comment keeps only the sentence
  that explains why.
  https://lore.kernel.org/all/20261218162511.3b9b2d30@kernel.org/
- Background, unchanged from v2: this follows Stefano's question on
  2388bb763e32 ("vsock: only deliver taps to namespaces that can reach
  the device"). Creating a vsockmon has always passed only RTM_NEWLINK's
  netlink_net_capable(), so the initial-user-namespace requirement is
  new, not a restoration of something the netns series removed.
- The Fixes tag is there because netdev asks for one on fixes. If you
  would rather this not reach stable because of the behaviour change,
  I'm happy to drop it.
- Tested on x86_64 net-next 52ea7895c537 (QEMU, KASAN), with and without
  the patch. Without it, an unprivileged user in a new user and network
  namespace created a vsockmon. With it, that fails with the extack
  message; root in the initial namespace can still create a vsockmon,
  capture loopback vsock traffic (payload seen) and move the device to
  another netns. No KASAN or WARN reports in either kernel.
- Found and fixed with AI assistance, per
  Documentation/process/coding-assistants.rst.
---
Changes in v3:
- Drop the netns_immutable flag (Jakub).
- Drop the comment sentence that restated the code (Jakub).
- Update the commit message to match.
- Sent as RFC while net-next is closed.
- Link to v2: https://patch.msgid.link/20261210-vsockmon-init-cap-v2-1-82fcae488abe@jamessawyer.co.uk

Changes in v2:
- Add the missing Signed-off-by. No code change.
- Link to v1: https://patch.msgid.link/20261209-vsockmon-init-cap-v1-1-42571eebe844@jamessawyer.co.uk
---
 drivers/net/vsockmon.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/drivers/net/vsockmon.c b/drivers/net/vsockmon.c
index 53fb76d574c6..2ef95c5775ef 100644
--- a/drivers/net/vsockmon.c
+++ b/drivers/net/vsockmon.c
@@ -97,10 +97,28 @@ static void vsockmon_setup(struct net_device *dev)
 	dev->pcpu_stat_type = NETDEV_PCPU_STAT_LSTATS;
 }
 
+static int vsockmon_newlink(struct net_device *dev,
+			    struct rtnl_newlink_params *params,
+			    struct netlink_ext_ack *extack)
+{
+	/* vsock taps receive packets from every network namespace that can
+	 * reach the sender, and on kernels or configurations without vsock
+	 * namespace isolation that is all of them.
+	 */
+	if (!capable(CAP_NET_ADMIN)) {
+		NL_SET_ERR_MSG(extack,
+			       "vsockmon requires CAP_NET_ADMIN in the initial user namespace");
+		return -EPERM;
+	}
+
+	return register_netdevice(dev);
+}
+
 static struct rtnl_link_ops vsockmon_link_ops __read_mostly = {
 	.kind			= "vsockmon",
 	.priv_size		= sizeof(struct vsockmon),
 	.setup			= vsockmon_setup,
+	.newlink		= vsockmon_newlink,
 };
 
 static __init int vsockmon_register(void)

---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261209-vsockmon-init-cap-7ceade9e695d

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

