From: Bin Luo <luob87709@gmail.com>
Date: Sat, 26 Dec 2026 19:26:48 +0800
Subject: [PATCH net] ovpn: disallow TCP ULP stacking on ovpn sockets
To: Antonio Quartulli <antonio@openvpn.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Neal Cardwell <ncardwell@google.com>
Cc: Ralf Lici <ralf@mandelbit.com>, Sabrina Dubroca <sd@queasysnail.net>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Message-ID: <179828446712.377.14245712116673847307.ovpn-tcp-ulp-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798284467; l=4161;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=7WjFyJzG9nqgnPbfKXHV+gtgrNnn+LlrBVfLPo7NQXA=;
 b=p3/EXrlM24PGuLi2L8bqlgRtgpH0x+AOoJ85Bf2/VcL5T6qZCCKBbuRy17bIhcZvZbRAiXjMz
 jKOwL8tqcNlCvvCaEpaQIJybCB5uo4FJ+4B3GVFDyAddQrjShi8wAaC
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ovpn replaces sk->sk_prot on attached TCP sockets and unconditionally
restores the saved sk_prot on detach, which is incompatible with TCP
ULPs such as kTLS or espintcp that also install their own sk_prot and
cleanup callbacks.

Currently ovpn_tcp_socket_attach() only checks sk->sk_user_data, which
ULPs leave NULL, and ovpn_tcp_build_protos() inherits tcp_setsockopt(),
allowing a ULP to be stacked onto an ovpn TCP socket in either order.
Attaching kTLS after ovpn and then deleting the peer clobbers
sk->sk_prot back to tcp_prot, bypassing tls_sk_proto_close() on close,
leaking the TLS context, and triggering WARN_ON_ONCE(sk->sk_forward_alloc)
in inet_sock_destruct() when an open TX record is present.

Reject sockets that already have a ULP in ovpn_tcp_socket_attach(),
reject TCP_ULP in a dedicated ovpn_tcp_setsockopt() wrapper, and use
WRITE_ONCE() when swapping sk->sk_prot.  Also check
sk->sk_prot->setsockopt under lock_sock() in __tcp_set_ulp() so a
concurrent setsockopt(TCP_ULP) cannot race with
ovpn_tcp_socket_attach() after loading tcp_prot.

Fixes: 11851cbd60ea ("ovpn: implement TCP transport")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/net/ovpn/tcp.c | 20 +++++++++++++++-----
 net/ipv4/tcp_ulp.c     |  4 ++++
 2 files changed, 19 insertions(+), 5 deletions(-)

diff --git a/drivers/net/ovpn/tcp.c b/drivers/net/ovpn/tcp.c
index f6a64e0..8aac85a 100644
--- a/drivers/net/ovpn/tcp.c
+++ b/drivers/net/ovpn/tcp.c
@@ -209,7 +209,7 @@ void ovpn_tcp_socket_detach(struct ovpn_socket *ovpn_sock)
 	/* restore CBs that were saved in ovpn_sock_set_tcp_cb() */
 	sk->sk_data_ready = peer->tcp.sk_cb.sk_data_ready;
 	sk->sk_write_space = peer->tcp.sk_cb.sk_write_space;
-	sk->sk_prot = peer->tcp.sk_cb.prot;
+	WRITE_ONCE(sk->sk_prot, peer->tcp.sk_cb.prot);
 
 	/* tcp_close() may race this function and could set
 	 * sk->sk_socket to NULL. It does so by invoking
@@ -554,8 +554,8 @@ int ovpn_tcp_socket_attach(struct ovpn_socket *ovpn_sock,
 	};
 	int ret;
 
-	/* make sure no pre-existing encapsulation handler exists */
-	if (ovpn_sock->sk->sk_user_data)
+	/* make sure no pre-existing encapsulation handler or ULP exists */
+	if (ovpn_sock->sk->sk_user_data || inet_csk_has_ulp(ovpn_sock->sk))
 		return -EBUSY;
 	rcu_assign_sk_user_data(ovpn_sock->sk, ovpn_sock);
 
@@ -591,10 +591,10 @@ int ovpn_tcp_socket_attach(struct ovpn_socket *ovpn_sock,
 	ovpn_sock->sk->sk_write_space = ovpn_tcp_write_space;
 
 	if (ovpn_sock->sk->sk_family == AF_INET) {
-		ovpn_sock->sk->sk_prot = &ovpn_tcp_prot;
+		WRITE_ONCE(ovpn_sock->sk->sk_prot, &ovpn_tcp_prot);
 		ovpn_sock->sk->sk_socket->ops = &ovpn_tcp_ops;
 	} else {
-		ovpn_sock->sk->sk_prot = &ovpn_tcp6_prot;
+		WRITE_ONCE(ovpn_sock->sk->sk_prot, &ovpn_tcp6_prot);
 		ovpn_sock->sk->sk_socket->ops = &ovpn_tcp6_ops;
 	}
 
@@ -669,6 +669,15 @@ static __poll_t ovpn_tcp_poll(struct file *file, struct socket *sock,
 	return mask;
 }
 
+static int ovpn_tcp_setsockopt(struct sock *sk, int level, int optname,
+			       sockptr_t optval, unsigned int optlen)
+{
+	if (level == SOL_TCP && optname == TCP_ULP)
+		return -EBUSY;
+
+	return tcp_prot.setsockopt(sk, level, optname, optval, optlen);
+}
+
 static void ovpn_tcp_build_protos(struct proto *new_prot,
 				  struct proto_ops *new_ops,
 				  const struct proto *orig_prot,
@@ -681,6 +690,7 @@ static void ovpn_tcp_build_protos(struct proto *new_prot,
 	new_prot->disconnect = ovpn_tcp_disconnect;
 	new_prot->close = ovpn_tcp_close;
 	new_prot->release_cb = ovpn_tcp_release;
+	new_prot->setsockopt = ovpn_tcp_setsockopt;
 	new_ops->poll = ovpn_tcp_poll;
 }
 
diff --git a/net/ipv4/tcp_ulp.c b/net/ipv4/tcp_ulp.c
index b58045d..dc9d10d 100644
--- a/net/ipv4/tcp_ulp.c
+++ b/net/ipv4/tcp_ulp.c
@@ -136,6 +136,10 @@ static int __tcp_set_ulp(struct sock *sk, const struct tcp_ulp_ops *ulp_ops)
 	if (icsk->icsk_ulp_ops)
 		goto out_err;
 
+	err = -EBUSY;
+	if (READ_ONCE(sk->sk_prot)->setsockopt != tcp_setsockopt)
+		goto out_err;
+
 	err = -EINVAL;
 	if (sk_has_decrypt_user(sk))
 		goto out_err;

