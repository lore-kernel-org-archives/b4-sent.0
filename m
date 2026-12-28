From: Bin Luo <luob87709@gmail.com>
Date: Mon, 28 Dec 2026 20:02:53 +0800
Subject: [PATCH] SUNRPC: serialize socket callbacks with sk_callback_lock
 in svcsock
To: Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>, 
 linux-nfs@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-ID: <179845953719.383.14510169410070925043.sunrpc-svcsock-callback-lock-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798459537; l=8500;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=LortN6sJ5BOZ0JA3i3ejObfB5N/+AOlv5LgB7ayheb0=;
 b=V+YdG4PlPRr1aP5b5S3mMGQTJ69eyZohlK/HrA+GLABFeuDaE8f+oyuBZ3R1XY7DbxUHnFM+P
 rvn51s+RXtsBH2mGpILoKw0F9MRVktnVWqVlKw5cN9F5bz7VbzceFwS
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

svc_sock_detach() restores the original socket callbacks and clears
sk->sk_user_data while holding only lock_sock(sk), assuming that this
prevents concurrent callback execution before svc_sock_free() frees the
struct svc_sock.

However, several socket callbacks run without holding the socket lock:
- __udp_enqueue_schedule_skb() invokes sk->sk_data_ready() in softirq
  context without lock_sock() or bh_lock_sock(),
- TCP listening sockets invoke parent->sk_data_ready() from
  tcp_child_process() without locking the parent socket, and
- sock_wfree() invokes sk->sk_write_space() without lock_sock().

As a result, svc_data_ready(), svc_write_space(),
svc_tcp_listen_data_ready(), and svc_tcp_state_change() can read
sk->sk_user_data concurrently with svc_sock_detach() and dereference
svsk after svc_sock_free() has freed it:

  BUG: KASAN: slab-use-after-free in svc_data_ready+0xe8/0x3c0
  Read of size 8 at addr ffff88800b9fc038 by task svcsock_uaf_qa/117
  Call Trace:
   <IRQ>
   svc_data_ready+0xe8/0x3c0
   __udp_enqueue_schedule_skb+0x9a7/0x12d0
   udp_queue_rcv_one_skb+0x6cd/0xc50
   ...
  Freed by task 108:
   kfree+0x303/0x530
   svc_xprt_free+0x216/0x420
   svc_xprt_destroy_all+0x1c5/0x400
   nfsd_nl_listener_set_doit+0x5c1/0x3680

Protect sk->sk_user_data and callback installation/restoration in
svc_udp_init(), svc_tcp_init(), svc_tcp_accept(), and svc_sock_detach()
with write_lock_bh(&sk->sk_callback_lock), and take
read_lock_bh(&sk->sk_callback_lock) in the four svcsock callbacks,
calling the saved original callback after releasing sk_callback_lock.

Fixes: 069c225b8820 ("SUNRPC: lock the socket while detaching it")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/sunrpc/svcsock.c | 88 ++++++++++++++++++++++++++++----------------
 1 file changed, 57 insertions(+), 31 deletions(-)

diff --git a/net/sunrpc/svcsock.c b/net/sunrpc/svcsock.c
index 5744235..4f53670 100644
--- a/net/sunrpc/svcsock.c
+++ b/net/sunrpc/svcsock.c
@@ -345,20 +345,24 @@ static void svc_sock_secure_port(struct svc_rqst *rqstp)
  */
 static void svc_data_ready(struct sock *sk)
 {
-	struct svc_sock	*svsk = (struct svc_sock *)sk->sk_user_data;
+	void (*odata)(struct sock *sk) = NULL;
+	struct svc_sock	*svsk;
 
 	trace_sk_data_ready(sk);
 
+	read_lock_bh(&sk->sk_callback_lock);
+	svsk = sk->sk_user_data;
 	if (svsk) {
-		/* Refer to svc_setup_socket() for details. */
-		rmb();
-		svsk->sk_odata(sk);
+		odata = svsk->sk_odata;
 		trace_svcsock_data_ready(&svsk->sk_xprt, 0);
-		if (test_bit(XPT_HANDSHAKE, &svsk->sk_xprt.xpt_flags))
-			return;
-		if (!test_and_set_bit(XPT_DATA, &svsk->sk_xprt.xpt_flags))
+		if (!test_bit(XPT_HANDSHAKE, &svsk->sk_xprt.xpt_flags) &&
+		    !test_and_set_bit(XPT_DATA, &svsk->sk_xprt.xpt_flags))
 			svc_xprt_enqueue(&svsk->sk_xprt);
 	}
+	read_unlock_bh(&sk->sk_callback_lock);
+
+	if (odata)
+		odata(sk);
 }
 
 /*
@@ -366,15 +370,20 @@ static void svc_data_ready(struct sock *sk)
  */
 static void svc_write_space(struct sock *sk)
 {
-	struct svc_sock	*svsk = (struct svc_sock *)(sk->sk_user_data);
+	void (*owspace)(struct sock *sk) = NULL;
+	struct svc_sock	*svsk;
 
+	read_lock_bh(&sk->sk_callback_lock);
+	svsk = sk->sk_user_data;
 	if (svsk) {
-		/* Refer to svc_setup_socket() for details. */
-		rmb();
 		trace_svcsock_write_space(&svsk->sk_xprt, 0);
-		svsk->sk_owspace(sk);
+		owspace = svsk->sk_owspace;
 		svc_xprt_enqueue(&svsk->sk_xprt);
 	}
+	read_unlock_bh(&sk->sk_callback_lock);
+
+	if (owspace)
+		owspace(sk);
 }
 
 static int svc_tcp_has_wspace(struct svc_xprt *xprt)
@@ -775,8 +784,11 @@ static void svc_udp_init(struct svc_sock *svsk, struct svc_serv *serv)
 	svc_xprt_init(sock_net(svsk->sk_sock->sk), &svc_udp_class,
 		      &svsk->sk_xprt, serv);
 	clear_bit(XPT_CACHE_AUTH, &svsk->sk_xprt.xpt_flags);
+	write_lock_bh(&svsk->sk_sk->sk_callback_lock);
+	svsk->sk_sk->sk_user_data = svsk;
 	svsk->sk_sk->sk_data_ready = svc_data_ready;
 	svsk->sk_sk->sk_write_space = svc_write_space;
+	write_unlock_bh(&svsk->sk_sk->sk_callback_lock);
 
 	/* initialise setting must have enough space to
 	 * receive and respond to one request.
@@ -808,7 +820,8 @@ static void svc_udp_init(struct svc_sock *svsk, struct svc_serv *serv)
  */
 static void svc_tcp_listen_data_ready(struct sock *sk)
 {
-	struct svc_sock	*svsk = (struct svc_sock *)sk->sk_user_data;
+	void (*odata)(struct sock *sk) = NULL;
+	struct svc_sock	*svsk;
 
 	trace_sk_data_ready(sk);
 
@@ -826,13 +839,17 @@ static void svc_tcp_listen_data_ready(struct sock *sk)
 	if (sk->sk_state != TCP_LISTEN)
 		return;
 
+	read_lock_bh(&sk->sk_callback_lock);
+	svsk = sk->sk_user_data;
 	if (svsk) {
-		/* Refer to svc_setup_socket() for details. */
-		rmb();
-		svsk->sk_odata(sk);
+		odata = svsk->sk_odata;
 		set_bit(XPT_CONN, &svsk->sk_xprt.xpt_flags);
 		svc_xprt_enqueue(&svsk->sk_xprt);
 	}
+	read_unlock_bh(&sk->sk_callback_lock);
+
+	if (odata)
+		odata(sk);
 }
 
 /*
@@ -840,16 +857,21 @@ static void svc_tcp_listen_data_ready(struct sock *sk)
  */
 static void svc_tcp_state_change(struct sock *sk)
 {
-	struct svc_sock	*svsk = (struct svc_sock *)sk->sk_user_data;
+	void (*ostate)(struct sock *sk) = NULL;
+	struct svc_sock	*svsk;
 
+	read_lock_bh(&sk->sk_callback_lock);
+	svsk = sk->sk_user_data;
 	if (svsk) {
-		/* Refer to svc_setup_socket() for details. */
-		rmb();
-		svsk->sk_ostate(sk);
+		ostate = svsk->sk_ostate;
 		trace_svcsock_tcp_state(&svsk->sk_xprt, svsk->sk_sock);
 		if (sk->sk_state != TCP_ESTABLISHED)
 			svc_xprt_deferred_close(&svsk->sk_xprt);
 	}
+	read_unlock_bh(&sk->sk_callback_lock);
+
+	if (ostate)
+		ostate(sk);
 }
 
 /*
@@ -889,9 +911,12 @@ static struct svc_xprt *svc_tcp_accept(struct svc_xprt *xprt)
 	slen = err;
 
 	/* Reset the inherited callbacks before calling svc_setup_socket */
+	write_lock_bh(&newsock->sk->sk_callback_lock);
+	newsock->sk->sk_user_data = NULL;
 	newsock->sk->sk_state_change = svsk->sk_ostate;
 	newsock->sk->sk_data_ready = svsk->sk_odata;
 	newsock->sk->sk_write_space = svsk->sk_owspace;
+	write_unlock_bh(&newsock->sk->sk_callback_lock);
 
 	/* make sure that a write doesn't block forever when
 	 * low on memory
@@ -1422,13 +1447,12 @@ static void svc_tcp_init(struct svc_sock *svsk, struct svc_serv *serv)
 		strcpy(svsk->sk_xprt.xpt_remotebuf, "listener");
 		set_bit(XPT_LISTENER, &svsk->sk_xprt.xpt_flags);
 		set_bit(XPT_RPCB_UNREG, &svsk->sk_xprt.xpt_flags);
-		sk->sk_data_ready = svc_tcp_listen_data_ready;
 		set_bit(XPT_CONN, &svsk->sk_xprt.xpt_flags);
+		write_lock_bh(&sk->sk_callback_lock);
+		sk->sk_user_data = svsk;
+		sk->sk_data_ready = svc_tcp_listen_data_ready;
+		write_unlock_bh(&sk->sk_callback_lock);
 	} else {
-		sk->sk_state_change = svc_tcp_state_change;
-		sk->sk_data_ready = svc_data_ready;
-		sk->sk_write_space = svc_write_space;
-
 		svsk->sk_marker = xdr_zero;
 		svsk->sk_tcplen = 0;
 		svsk->sk_datalen = 0;
@@ -1438,6 +1462,13 @@ static void svc_tcp_init(struct svc_sock *svsk, struct svc_serv *serv)
 		tcp_sock_set_nodelay(sk);
 
 		set_bit(XPT_DATA, &svsk->sk_xprt.xpt_flags);
+		write_lock_bh(&sk->sk_callback_lock);
+		sk->sk_user_data = svsk;
+		sk->sk_state_change = svc_tcp_state_change;
+		sk->sk_data_ready = svc_data_ready;
+		sk->sk_write_space = svc_write_space;
+		write_unlock_bh(&sk->sk_callback_lock);
+
 		switch (sk->sk_state) {
 		case TCP_SYN_RECV:
 		case TCP_ESTABLISHED:
@@ -1528,13 +1559,6 @@ static struct svc_sock *svc_setup_socket(struct svc_serv *serv,
 	svsk->sk_ostate = inet->sk_state_change;
 	svsk->sk_odata = inet->sk_data_ready;
 	svsk->sk_owspace = inet->sk_write_space;
-	/*
-	 * This barrier is necessary in order to prevent race condition
-	 * with svc_data_ready(), svc_tcp_listen_data_ready(), and others
-	 * when calling callbacks above.
-	 */
-	wmb();
-	inet->sk_user_data = svsk;
 
 	/* Initialize the socket */
 	if (sock->type == SOCK_DGRAM)
@@ -1697,10 +1721,12 @@ static void svc_sock_detach(struct svc_xprt *xprt)
 
 	/* put back the old socket callbacks */
 	lock_sock(sk);
+	write_lock_bh(&sk->sk_callback_lock);
 	sk->sk_state_change = svsk->sk_ostate;
 	sk->sk_data_ready = svsk->sk_odata;
 	sk->sk_write_space = svsk->sk_owspace;
 	sk->sk_user_data = NULL;
+	write_unlock_bh(&sk->sk_callback_lock);
 	release_sock(sk);
 }
 

