From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 10 Dec 2026 12:02:25 +0000
Subject: [PATCH net-next v2] vsockmon: require CAP_NET_ADMIN in the initial
 user namespace
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-vsockmon-init-cap-v2-1-82fcae488abe@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NzQ6CMBCEX8Xs2SW04Uc8+R6GQymrFEJLugUhh
 HcX8O7xy8x8swKTN8Rwv6zgaTJsnN1BXi+gG2XfhKbeGWQsMyHjAid2uuudRWNNQK0GzDWpmgr
 KirSGfTd4epn5dD7BUkBLc4Dyl/BYtaTDoTy6jeHg/HLeT+Jc/HmaBApMZJoLoopuSfJoVU/M6
 rOQj7SLxg7Kbdu+yN9CRNYAAAA=
X-Change-ID: 20261209-vsockmon-init-cap-7ceade9e695d
To: Stefano Garzarella <sgarzare@redhat.com>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, Simon Horman <horms@kernel.org>, 
 Stefan Hajnoczi <stefanha@redhat.com>, virtualization@lists.linux.dev, 
 kvm@vger.kernel.org, netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796904146; l=5845;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Et5PPORTYjlIjDncoiZu4tVqY6r05t4x5WqtUaDqLvc=;
 b=uu7szWRMdZ0XmoVFtVcsKo59lo6NH6mzEL+OcFEhaKrLsGg1K7IeGtDeDJ+LSzzClFna7YrOR
 lfL5oQjoK+jCdGk7+DnOn66vn/Dt5aW82lujtmhTqRm562OH9mlKpy4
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

Require CAP_NET_ADMIN in the initial user namespace to create a vsockmon,
and mark the device netns-immutable so a tap created by a privileged user
cannot be moved into a less privileged namespace afterwards.

The only behaviour change is for a vsockmon created from a non-initial
user namespace, which now fails with an extack message. Root in the
initial user namespace, including privileged containers that share it,
is unaffected.

This issue was found and the fix written with AI assistance.

Fixes: 0b2e66448ba2 ("VSOCK: Add vsockmon device")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Notes for reviewers (not for the commit):
- This is the follow-up to Stefano's question on 2388bb763e32 ("vsock:
  only deliver taps to namespaces that can reach the device"): a user in a
  global-mode namespace can create a user namespace, gain namespace-local
  CAP_NET_ADMIN and capture all global vsock traffic.
  https://lore.kernel.org/all/20261116-vsock-tap-net-v1-1-7e24f45adad3@meta.com/
- On Bobby's point that the checks should only apply where CAP_NET_ADMIN
  was required before the netns work: creating a vsockmon has always
  passed RTM_NEWLINK's netlink_net_capable(), which is checked against the
  netns's owning user namespace, and the tap list was global. So the
  initial-user-namespace requirement is new; it is not a restoration of
  something the netns series removed.
- On Paolo's compatibility concern: the only users who lose anything are
  those creating a vsockmon from a non-initial user namespace. Root on the
  host and privileged containers that share the initial user namespace
  are unaffected. I don't know of a tool that relies on unprivileged
  vsockmon creation; if you know of one, I'd like to hear about it.
- Targeted at net-next, where 2388bb763e32 went, because of Paolo's
  compatibility concern. netdev rules ask for a Fixes tag on fixes in
  either tree, so I added one. If you would
  rather this not reach stable because of the behaviour change, I'm happy
  to drop it.
- Tested on x86_64 net-next 984c1923938c (QEMU/KVM), which includes
  2388bb763e32. Without the patch, an unprivileged user in a new user and
  network namespace (default global vsock mode) created a vsockmon and
  captured another user's loopback vsock payload. With the patch, creation
  fails with the extack message, root in the initial namespace can still
  create a vsockmon and capture, and moving it to another netns fails
  because the device is netns-immutable. The same result was seen earlier
  on arm64 7.4-rc3 (net). W=1 build of vsockmon.o is clean.
- Found and fixed with AI assistance, per
  Documentation/process/coding-assistants.rst. The test scripts are
  available on request.
---
Changes in v2:
- Add the missing Signed-off-by. No code change.
- Link to v1: https://patch.msgid.link/20261209-vsockmon-init-cap-v1-1-42571eebe844@jamessawyer.co.uk
---
 drivers/net/vsockmon.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/drivers/net/vsockmon.c b/drivers/net/vsockmon.c
index 53fb76d574c6..d7d3754ac3e7 100644
--- a/drivers/net/vsockmon.c
+++ b/drivers/net/vsockmon.c
@@ -95,12 +95,37 @@ static void vsockmon_setup(struct net_device *dev)
 
 	dev->mtu = DEFAULT_MTU;
 	dev->pcpu_stat_type = NETDEV_PCPU_STAT_LSTATS;
+
+	/* A tap may only see what its creator was allowed to see; do not
+	 * let it be handed to another namespace after creation.
+	 */
+	dev->netns_immutable = true;
+}
+
+static int vsockmon_newlink(struct net_device *dev,
+			    struct rtnl_newlink_params *params,
+			    struct netlink_ext_ack *extack)
+{
+	/* vsock taps receive packets from every network namespace that can
+	 * reach the sender, and on kernels or configurations without vsock
+	 * namespace isolation that is all of them. Namespace-local
+	 * CAP_NET_ADMIN, which any user gets from a user namespace, must
+	 * not be enough to watch other namespaces' traffic.
+	 */
+	if (!capable(CAP_NET_ADMIN)) {
+		NL_SET_ERR_MSG(extack,
+			       "vsockmon requires CAP_NET_ADMIN in the initial user namespace");
+		return -EPERM;
+	}
+
+	return register_netdevice(dev);
 }
 
 static struct rtnl_link_ops vsockmon_link_ops __read_mostly = {
 	.kind			= "vsockmon",
 	.priv_size		= sizeof(struct vsockmon),
 	.setup			= vsockmon_setup,
+	.newlink		= vsockmon_newlink,
 };
 
 static __init int vsockmon_register(void)

---
base-commit: 984c1923938c745ae5f286c48af047a589ffcaa1
change-id: 20261209-vsockmon-init-cap-7ceade9e695d

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

