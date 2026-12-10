From: Bin Luo <luob87709@gmail.com>
To: James Chapman <jchapman@katalix.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Simon Horman <horms@kernel.org>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org
Subject: [PATCH net] l2tp: hold module reference for session and netlink
 ops
Date: Thu, 10 Dec 2026 15:49:11 +0800
Message-ID: <20261210074911.501-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888951; l=10124;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=JIiqNyAjkCLb+Dw+vCaG7ihd5b0vHov7N8W8x00+HgA=;
 b=+k+ezDgE6MJkw2ytkR1vPrKufZNwI8yFC+yopeDpcWfvFRD9r/WkgiaJXE+k/TzblDxkt5RGK
 oESKBvU/YIABJD24WmSMYnjNU8fTVZ0KmshGxUV+yvoYPhoEJnzXhkj
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Pseudowire modules (l2tp_ppp, l2tp_eth) register callbacks in struct
l2tp_session (recv_skb, session_close, show) and in l2tp_nl_cmd_ops, but
their module lifetime is not properly pinned:

1. l2tp_ppp takes no module reference at all for sessions created via
   netlink (pppol2tp_session_create()) or during asynchronous
   l2tp_session_del_work() after a PPPoL2TP socket closes. Unloading
   l2tp_ppp while an L2TPv3 PPP session exists succeeds immediately; the
   next tunnel teardown, debugfs read, or received packet then jumps into
   unloaded module code and panics the kernel:

     Workqueue: l2tp l2tp_session_del_work [l2tp_core]
     RIP: 0010:0xffffffffc002b611
     Code: cc cc cc ... <cc> cc cc ...
     Modules linked in: l2tp_netlink l2tp_core [last unloaded: l2tp_ppp]

2. l2tp_eth_create() calls __module_get(THIS_MODULE) after rtnl_unlock()
   and after l2tp_session_register(), while l2tp_eth_delete() calls
   module_put(THIS_MODULE) from inside l2tp_eth itself. A concurrent
   tunnel close can run l2tp_eth_delete() and module_put() before
   __module_get() executes, underflowing the module refcount. Furthermore,
   l2tp_netlink invokes ops->session_create() without holding a module
   reference on the pseudowire module, so a concurrent rmmod l2tp_eth can
   transition the module to MODULE_STATE_GOING, block in l2tp_eth_exit()
   on genl_lock(), and unload l2tp_eth after l2tp_eth_create() calls
   __module_get() on the dying module, leaving a live session and
   net_device pointing into freed module text.

Fix both issues by tracking the owning pseudowire module directly:

- Add struct module *owner to struct l2tp_session, acquired via
  try_module_get(owner) in l2tp_session_create() and released via
  module_put(owner) in l2tp_session_free() (in l2tp_core) after
  session_close() and all session references have completed. Remove the
  racy __module_get()/module_put() calls from l2tp_eth.
- Add struct module *owner to struct l2tp_nl_cmd_ops and guard
  ops->session_create() and ops->session_delete() in l2tp_netlink with
  try_module_get()/module_put().

Fixes: fd558d186df2 ("l2tp: Split pppol2tp patch into separate l2tp and ppp parts")
Fixes: d9e31d17ceba ("l2tp: Add L2TP ethernet pseudowire support")
Fixes: 309795f4bec2 ("l2tp: Add netlink control API for L2TP")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/l2tp/l2tp_core.c    | 15 +++++++++++++--
 net/l2tp/l2tp_core.h    |  6 +++++-
 net/l2tp/l2tp_eth.c     | 13 ++++---------
 net/l2tp/l2tp_netlink.c | 22 ++++++++++++++--------
 net/l2tp/l2tp_ppp.c     |  6 ++++--
 5 files changed, 40 insertions(+), 22 deletions(-)

diff --git a/net/l2tp/l2tp_core.c b/net/l2tp/l2tp_core.c
index 0cd3e38bf662..6202d9abb29c 100644
--- a/net/l2tp/l2tp_core.c
+++ b/net/l2tp/l2tp_core.c
@@ -168,10 +168,13 @@ static void l2tp_tunnel_free(struct l2tp_tunnel *tunnel)
 
 static void l2tp_session_free(struct l2tp_session *session)
 {
+	struct module *owner = session->owner;
+
 	trace_free_session(session);
 	if (session->tunnel)
 		l2tp_tunnel_put(session->tunnel);
 	kfree_rcu(session, rcu);
+	module_put(owner);
 }
 
 struct l2tp_tunnel *l2tp_sk_to_tunnel(const struct sock *sk)
@@ -1784,14 +1787,21 @@ static void l2tp_session_set_header_len(struct l2tp_session *session, int versio
 	}
 }
 
-struct l2tp_session *l2tp_session_create(int priv_size, struct l2tp_tunnel *tunnel, u32 session_id,
-					 u32 peer_session_id, struct l2tp_session_cfg *cfg)
+struct l2tp_session *l2tp_session_create(int priv_size,
+					 struct l2tp_tunnel *tunnel,
+					 u32 session_id, u32 peer_session_id,
+					 struct l2tp_session_cfg *cfg,
+					 struct module *owner)
 {
 	struct l2tp_session *session;
 
+	if (!try_module_get(owner))
+		return ERR_PTR(-ENODEV);
+
 	session = kzalloc(sizeof(*session) + priv_size, GFP_KERNEL);
 	if (session) {
 		session->magic = L2TP_SESSION_MAGIC;
+		session->owner = owner;
 
 		session->session_id = session_id;
 		session->peer_session_id = peer_session_id;
@@ -1837,6 +1847,7 @@ struct l2tp_session *l2tp_session_create(int priv_size, struct l2tp_tunnel *tunn
 		return session;
 	}
 
+	module_put(owner);
 	return ERR_PTR(-ENOMEM);
 }
 EXPORT_SYMBOL_GPL(l2tp_session_create);
diff --git a/net/l2tp/l2tp_core.h b/net/l2tp/l2tp_core.h
index 25ae4c25d3ef..3e6fccb27be9 100644
--- a/net/l2tp/l2tp_core.h
+++ b/net/l2tp/l2tp_core.h
@@ -18,6 +18,7 @@
 /* Random numbers used for internal consistency checks of tunnel and session structures */
 #define L2TP_SESSION_MAGIC	0x0C04EB7D
 
+struct module;
 struct sk_buff;
 
 struct l2tp_stats {
@@ -104,6 +105,7 @@ struct l2tp_session {
 	enum l2tp_pwtype	pwtype;
 	struct l2tp_stats	stats;
 	struct work_struct	del_work;
+	struct module		*owner;		/* pseudowire module owner */
 
 	/* Session receive handler for data packets.
 	 * Each pseudowire implementation should implement this callback in order to
@@ -185,6 +187,7 @@ struct l2tp_tunnel {
 
 /* Pseudowire ops callbacks for use with the l2tp genetlink interface */
 struct l2tp_nl_cmd_ops {
+	struct module *owner;
 	/* The pseudowire session create callback is responsible for creating a session
 	 * instance for a specific pseudowire type.
 	 * It must call l2tp_session_create and l2tp_session_register to register the
@@ -242,7 +245,8 @@ void l2tp_tunnel_delete(struct l2tp_tunnel *tunnel);
 struct l2tp_session *l2tp_session_create(int priv_size,
 					 struct l2tp_tunnel *tunnel,
 					 u32 session_id, u32 peer_session_id,
-					 struct l2tp_session_cfg *cfg);
+					 struct l2tp_session_cfg *cfg,
+					 struct module *owner);
 int l2tp_session_register(struct l2tp_session *session,
 			  struct l2tp_tunnel *tunnel);
 void l2tp_session_delete(struct l2tp_session *session);
diff --git a/net/l2tp/l2tp_eth.c b/net/l2tp/l2tp_eth.c
index a4956ef9574c..406031d8925d 100644
--- a/net/l2tp/l2tp_eth.c
+++ b/net/l2tp/l2tp_eth.c
@@ -153,13 +153,9 @@ static void l2tp_eth_delete(struct l2tp_session *session)
 
 		rtnl_lock();
 		dev = rtnl_dereference(spriv->dev);
-		if (dev) {
+		if (dev)
 			unregister_netdevice(dev);
-			rtnl_unlock();
-			module_put(THIS_MODULE);
-		} else {
-			rtnl_unlock();
-		}
+		rtnl_unlock();
 	}
 }
 
@@ -244,7 +240,7 @@ static int l2tp_eth_create(struct net *net, struct l2tp_tunnel *tunnel,
 	}
 
 	session = l2tp_session_create(sizeof(*spriv), tunnel, session_id,
-				      peer_session_id, cfg);
+				      peer_session_id, cfg, THIS_MODULE);
 	if (IS_ERR(session)) {
 		rc = PTR_ERR(session);
 		goto err;
@@ -303,8 +299,6 @@ static int l2tp_eth_create(struct net *net, struct l2tp_tunnel *tunnel,
 
 	l2tp_session_put(session);
 
-	__module_get(THIS_MODULE);
-
 	return 0;
 
 err_sess_dev:
@@ -317,6 +311,7 @@ err:
 }
 
 static const struct l2tp_nl_cmd_ops l2tp_eth_nl_cmd_ops = {
+	.owner		= THIS_MODULE,
 	.session_create	= l2tp_eth_create,
 	.session_delete	= l2tp_session_delete,
 };
diff --git a/net/l2tp/l2tp_netlink.c b/net/l2tp/l2tp_netlink.c
index a07009d4cb00..3ac777015ad7 100644
--- a/net/l2tp/l2tp_netlink.c
+++ b/net/l2tp/l2tp_netlink.c
@@ -536,6 +536,7 @@ static int l2tp_nl_cmd_session_create(struct sk_buff *skb, struct genl_info *inf
 	int ret = 0;
 	struct l2tp_tunnel *tunnel;
 	struct l2tp_session *session;
+	const struct l2tp_nl_cmd_ops *ops;
 	struct l2tp_session_cfg cfg = { 0, };
 	struct net *net = genl_info_net(info);
 
@@ -634,15 +635,15 @@ static int l2tp_nl_cmd_session_create(struct sk_buff *skb, struct genl_info *inf
 		genl_lock();
 	}
 #endif
-	if (!l2tp_nl_cmd_ops[cfg.pw_type] || !l2tp_nl_cmd_ops[cfg.pw_type]->session_create) {
+	ops = l2tp_nl_cmd_ops[cfg.pw_type];
+	if (!ops || !ops->session_create || !try_module_get(ops->owner)) {
 		ret = -EPROTONOSUPPORT;
 		goto out_tunnel;
 	}
 
-	ret = l2tp_nl_cmd_ops[cfg.pw_type]->session_create(net, tunnel,
-							   session_id,
-							   peer_session_id,
-							   &cfg);
+	ret = ops->session_create(net, tunnel, session_id, peer_session_id,
+				  &cfg);
+	module_put(ops->owner);
 
 	if (ret >= 0) {
 		session = l2tp_session_get(net, tunnel->sock, tunnel->version,
@@ -676,9 +677,14 @@ static int l2tp_nl_cmd_session_delete(struct sk_buff *skb, struct genl_info *inf
 			    session, L2TP_CMD_SESSION_DELETE);
 
 	pw_type = session->pwtype;
-	if (pw_type < __L2TP_PWTYPE_MAX)
-		if (l2tp_nl_cmd_ops[pw_type] && l2tp_nl_cmd_ops[pw_type]->session_delete)
-			l2tp_nl_cmd_ops[pw_type]->session_delete(session);
+	if (pw_type < __L2TP_PWTYPE_MAX) {
+		const struct l2tp_nl_cmd_ops *ops = l2tp_nl_cmd_ops[pw_type];
+
+		if (ops && ops->session_delete && try_module_get(ops->owner)) {
+			ops->session_delete(session);
+			module_put(ops->owner);
+		}
+	}
 
 	l2tp_session_put(session);
 
diff --git a/net/l2tp/l2tp_ppp.c b/net/l2tp/l2tp_ppp.c
index 4f311d473a64..27cea17cf223 100644
--- a/net/l2tp/l2tp_ppp.c
+++ b/net/l2tp/l2tp_ppp.c
@@ -755,7 +755,8 @@ static int pppol2tp_connect(struct socket *sock, struct sockaddr_unsized *userva
 
 		session = l2tp_session_create(sizeof(struct pppol2tp_session),
 					      tunnel, info.session_id,
-					      info.peer_session_id, &cfg);
+					      info.peer_session_id, &cfg,
+					      THIS_MODULE);
 		if (IS_ERR(session)) {
 			error = PTR_ERR(session);
 			goto end;
@@ -855,7 +856,7 @@ static int pppol2tp_session_create(struct net *net, struct l2tp_tunnel *tunnel,
 	/* Allocate and initialize a new session context. */
 	session = l2tp_session_create(sizeof(struct pppol2tp_session),
 				      tunnel, session_id,
-				      peer_session_id, cfg);
+				      peer_session_id, cfg, THIS_MODULE);
 	if (IS_ERR(session)) {
 		error = PTR_ERR(session);
 		goto err;
@@ -1713,6 +1714,7 @@ static const struct pppox_proto pppol2tp_proto = {
 #ifdef CONFIG_L2TP_V3
 
 static const struct l2tp_nl_cmd_ops pppol2tp_nl_cmd_ops = {
+	.owner		= THIS_MODULE,
 	.session_create	= pppol2tp_session_create,
 	.session_delete	= l2tp_session_delete,
 };
-- 
2.43.0


