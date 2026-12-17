From: Martin Belanger <martin.nvme.dev@gmail.com>
Date: Thu, 17 Dec 2026 08:28:27 -0500
Subject: [PATCH RFC net-next v3 3/4] handshake: pass the traffic secrets in
 the DONE command
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-keyupdate-handshake-rfc-v3-3-e45efc101fde@gmail.com>
References: <20261217-keyupdate-handshake-rfc-v3-0-e45efc101fde@gmail.com>
In-Reply-To: <20261217-keyupdate-handshake-rfc-v3-0-e45efc101fde@gmail.com>
To: Sabrina Dubroca <sd@queasysnail.net>, 
 John Fastabend <john.fastabend@gmail.com>, Jakub Kicinski <kuba@kernel.org>, 
 Chuck Lever <cel@kernel.org>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Willem de Bruijn <willemb@google.com>, 
 Donald Hunter <donald.hunter@gmail.com>, 
 =?utf-8?q?Asbj=C3=B8rn_Sloth_T=C3=B8nnesen?= <ast@fiberby.net>, 
 Hannes Reinecke <hare@kernel.org>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Eric Biggers <ebiggers@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Ard Biesheuvel <ardb@kernel.org>, Herbert Xu <herbert@gondor.apana.org.au>, 
 Alistair Francis <alistair.francis@wdc.com>, 
 David Laight <david.laight.linux@gmail.com>, 
 Martin Belanger <martin.nvme.dev@gmail.com>, netdev@vger.kernel.org, 
 kernel-tls-handshake@lists.linux.dev, linux-nvme@lists.infradead.org, 
 linux-crypto@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Belanger <martin.belanger@dell.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514132; l=5115;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=1fsMTf4rGVVNT8VWQ86XaqjJ/5f03uYOxXCSZW/dIT8=;
 b=0nn+YqIWlm1E217c0xc69utVg02c0dGmEN0huI2vZ+OXsPJWupsStXx+E9OFt23qNaoPEuWqa
 h4my0/547YxDkA/FTdVCzE3VBh3A8bUPiaDwa+PzqBVWTNRQ5jSXc0U
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Martin Belanger <martin.belanger@dell.com>

Add the tx-secret and rx-secret attributes, so that the handshake agent
can pass the TLS 1.3 application traffic secrets to the kernel. An agent
that does not send them gets the current behavior. An agent detects
support from the policy of the DONE command.

Clear both attributes in the netlink message before the DONE command
returns.

The new attributes start at 5. Attribute 4 is reserved for the session
tag of the "TLS session tags" series.

Link: https://lore.kernel.org/r/20261211-tls-session-tags-v4-0-849356f6c73c@kernel.org
Reviewed-by: Hannes Reinecke <hare@kernel.org>
Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
 Documentation/netlink/specs/handshake.yaml | 13 +++++++++++++
 include/uapi/linux/handshake.h             |  2 ++
 net/handshake/genl.c                       |  6 ++++--
 net/handshake/netlink.c                    | 25 +++++++++++++++++++------
 4 files changed, 38 insertions(+), 8 deletions(-)

diff --git a/Documentation/netlink/specs/handshake.yaml b/Documentation/netlink/specs/handshake.yaml
index 0498ada2dd97..35953d0af7c7 100644
--- a/Documentation/netlink/specs/handshake.yaml
+++ b/Documentation/netlink/specs/handshake.yaml
@@ -96,6 +96,17 @@ attribute-sets:
         name: remote-auth
         type: s32
         multi-attr: true
+      -
+        name: tx-secret
+        type: binary
+        value: 5
+        checks:
+          max-len: 48
+      -
+        name: rx-secret
+        type: binary
+        checks:
+          max-len: 48
 
 operations:
   list:
@@ -133,6 +144,8 @@ operations:
             - status
             - sockfd
             - remote-auth
+            - tx-secret
+            - rx-secret
 
 mcast-groups:
   list:
diff --git a/include/uapi/linux/handshake.h b/include/uapi/linux/handshake.h
index f907aa082520..896a5c92ce89 100644
--- a/include/uapi/linux/handshake.h
+++ b/include/uapi/linux/handshake.h
@@ -59,6 +59,8 @@ enum {
 	HANDSHAKE_A_DONE_STATUS = 1,
 	HANDSHAKE_A_DONE_SOCKFD,
 	HANDSHAKE_A_DONE_REMOTE_AUTH,
+	HANDSHAKE_A_DONE_TX_SECRET = 5,
+	HANDSHAKE_A_DONE_RX_SECRET,
 
 	__HANDSHAKE_A_DONE_MAX,
 	HANDSHAKE_A_DONE_MAX = (__HANDSHAKE_A_DONE_MAX - 1)
diff --git a/net/handshake/genl.c b/net/handshake/genl.c
index 26e3efec64ca..245cf0875de8 100644
--- a/net/handshake/genl.c
+++ b/net/handshake/genl.c
@@ -18,10 +18,12 @@ static const struct nla_policy handshake_accept_nl_policy[HANDSHAKE_A_ACCEPT_HAN
 };
 
 /* HANDSHAKE_CMD_DONE - do */
-static const struct nla_policy handshake_done_nl_policy[HANDSHAKE_A_DONE_REMOTE_AUTH + 1] = {
+static const struct nla_policy handshake_done_nl_policy[HANDSHAKE_A_DONE_RX_SECRET + 1] = {
 	[HANDSHAKE_A_DONE_STATUS] = NLA_POLICY_MAX(NLA_U32, MAX_ERRNO),
 	[HANDSHAKE_A_DONE_SOCKFD] = { .type = NLA_S32, },
 	[HANDSHAKE_A_DONE_REMOTE_AUTH] = { .type = NLA_S32, },
+	[HANDSHAKE_A_DONE_TX_SECRET] = NLA_POLICY_MAX_LEN(48),
+	[HANDSHAKE_A_DONE_RX_SECRET] = NLA_POLICY_MAX_LEN(48),
 };
 
 /* Ops table for handshake */
@@ -37,7 +39,7 @@ static const struct genl_split_ops handshake_nl_ops[] = {
 		.cmd		= HANDSHAKE_CMD_DONE,
 		.doit		= handshake_nl_done_doit,
 		.policy		= handshake_done_nl_policy,
-		.maxattr	= HANDSHAKE_A_DONE_REMOTE_AUTH,
+		.maxattr	= HANDSHAKE_A_DONE_RX_SECRET,
 		.flags		= GENL_ADMIN_PERM | GENL_CMD_CAP_DO,
 	},
 };
diff --git a/net/handshake/netlink.c b/net/handshake/netlink.c
index 73b8314d9010..fc4ce822cbf7 100644
--- a/net/handshake/netlink.c
+++ b/net/handshake/netlink.c
@@ -130,6 +130,12 @@ int handshake_nl_accept_doit(struct sk_buff *skb, struct genl_info *info)
 	return err;
 }
 
+static void handshake_wipe_attr(struct nlattr *attr)
+{
+	if (attr)
+		memzero_explicit(nla_data(attr), nla_len(attr));
+}
+
 int handshake_nl_done_doit(struct sk_buff *skb, struct genl_info *info)
 {
 	struct net *net = sock_net(skb->sk);
@@ -137,20 +143,21 @@ int handshake_nl_done_doit(struct sk_buff *skb, struct genl_info *info)
 	struct socket *sock;
 	int fd, status, err;
 
-	if (GENL_REQ_ATTR_CHECK(info, HANDSHAKE_A_DONE_SOCKFD))
-		return -EINVAL;
+	if (GENL_REQ_ATTR_CHECK(info, HANDSHAKE_A_DONE_SOCKFD)) {
+		err = -EINVAL;
+		goto out;
+	}
 	fd = nla_get_s32(info->attrs[HANDSHAKE_A_DONE_SOCKFD]);
 
 	sock = sockfd_lookup(fd, &err);
 	if (!sock)
-		return err;
+		goto out;
 
 	req = handshake_req_hash_lookup(sock->sk);
 	if (!req) {
 		err = -EBUSY;
 		trace_handshake_cmd_done_err(net, req, sock->sk, err);
-		sockfd_put(sock);
-		return err;
+		goto out_put;
 	}
 
 	trace_handshake_cmd_done(net, req, sock->sk, fd);
@@ -160,8 +167,14 @@ int handshake_nl_done_doit(struct sk_buff *skb, struct genl_info *info)
 		status = -(int)nla_get_u32(info->attrs[HANDSHAKE_A_DONE_STATUS]);
 
 	handshake_complete(req, status, info);
+	err = 0;
+
+out_put:
 	sockfd_put(sock);
-	return 0;
+out:
+	handshake_wipe_attr(info->attrs[HANDSHAKE_A_DONE_TX_SECRET]);
+	handshake_wipe_attr(info->attrs[HANDSHAKE_A_DONE_RX_SECRET]);
+	return err;
 }
 
 static unsigned int handshake_net_id;

-- 
2.55.0

