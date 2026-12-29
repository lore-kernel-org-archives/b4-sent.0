From: Bin Luo <luob87709@gmail.com>
Date: Tue, 29 Dec 2026 12:54:00 +0800
Subject: [PATCH net] net: phonet: protect GPRS socket callbacks with RCU
To: Remi Denis-Courmont <courmisch@gmail.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org
Message-ID: <179852005539.515.13262833247922613396.phonet-gprs-rcu-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798520055; l=6624;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=hNzH81WSBTSFHQEop7OUtFLv9A8uKPYdUq/4kQcfkEk=;
 b=jgj9h1f/peNzwNquhaHibsRMFWrEM+FDRKrwSJPcZTBV2rcbIbWSJJvSpQ0XzaxjJXnfrO5xz
 ijwpjCOU21BC3Yq7++e4JgzON8Ftv2rQDw9xqGyF1D5SKBR5p6rmSN9
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gprs_attach() and gprs_detach() update sk->sk_user_data and the socket
callbacks under lock_sock(sk), while sock_wfree() invokes
sk->sk_write_space() (gprs_write_space()) without holding the socket
lock. When an outbound skb owned by the PEP socket is freed concurrently
with gprs_detach(), gprs_write_space() can dereference a NULL or freed
sk->sk_user_data pointer, causing a NULL pointer dereference or
use-after-free.

In addition, gprs_attach() took sock_hold(sk), logged dev->name, and
read dev->ifindex after releasing lock_sock(sk), while gprs_detach()
read sk->sk_user_data before taking lock_sock(sk) and pep_setsockopt()
updated pn->ifindex outside the socket lock.

Protect sk->sk_user_data with RCU in the GPRS socket callbacks (safe
because unregister_netdev() waits for an RCU grace period via
synchronize_net() before freeing the netdev private data), order
callback updates with rcu_assign_sk_user_data() and WRITE_ONCE(), and
keep pn->ifindex, sock_hold(), and the detach check under lock_sock(sk).

Found by static analysis and verified with a concurrent AF_PHONET
loopback reproducer under KASAN.

Fixes: 02a47617cdce ("Phonet: implement GPRS virtual interface over PEP socket")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/phonet/pep-gprs.c | 82 ++++++++++++++++++++++++++++++-------------
 net/phonet/pep.c      | 13 +++----
 2 files changed, 62 insertions(+), 33 deletions(-)

diff --git a/net/phonet/pep-gprs.c b/net/phonet/pep-gprs.c
index 7f68d86..7680c52 100644
--- a/net/phonet/pep-gprs.c
+++ b/net/phonet/pep-gprs.c
@@ -18,6 +18,7 @@
 #include <linux/if_phonet.h>
 #include <net/tcp_states.h>
 #include <net/phonet/gprs.h>
+#include <net/phonet/pep.h>
 
 #include <trace/events/sock.h>
 
@@ -64,14 +65,17 @@ static void gprs_writeable(struct gprs_dev *gp)
 
 static void gprs_state_change(struct sock *sk)
 {
-	struct gprs_dev *gp = sk->sk_user_data;
+	struct gprs_dev *gp;
 
-	if (sk->sk_state == TCP_CLOSE_WAIT) {
+	rcu_read_lock();
+	gp = rcu_dereference_sk_user_data(sk);
+	if (gp && sk->sk_state == TCP_CLOSE_WAIT) {
 		struct net_device *dev = gp->dev;
 
 		netif_stop_queue(dev);
 		netif_carrier_off(dev);
 	}
+	rcu_read_unlock();
 }
 
 static int gprs_recv(struct gprs_dev *gp, struct sk_buff *skb)
@@ -137,23 +141,41 @@ drop:
 
 static void gprs_data_ready(struct sock *sk)
 {
-	struct gprs_dev *gp = sk->sk_user_data;
+	struct gprs_dev *gp;
 	struct sk_buff *skb;
 
 	trace_sk_data_ready(sk);
 
-	while ((skb = pep_read(sk)) != NULL) {
-		skb_orphan(skb);
-		gprs_recv(gp, skb);
+	rcu_read_lock();
+	gp = rcu_dereference_sk_user_data(sk);
+	if (gp) {
+		while ((skb = pep_read(sk)) != NULL) {
+			skb_orphan(skb);
+			gprs_recv(gp, skb);
+		}
 	}
+	rcu_read_unlock();
 }
 
 static void gprs_write_space(struct sock *sk)
 {
-	struct gprs_dev *gp = sk->sk_user_data;
+	void (*write_space)(struct sock *sk) = NULL;
+	struct gprs_dev *gp;
 
-	if (netif_running(gp->dev))
-		gprs_writeable(gp);
+	rcu_read_lock();
+	gp = rcu_dereference_sk_user_data(sk);
+	if (gp) {
+		if (netif_running(gp->dev))
+			gprs_writeable(gp);
+	} else {
+		/* Pairs with rcu_assign_sk_user_data() in gprs_detach(). */
+		smp_rmb();
+		write_space = READ_ONCE(sk->sk_write_space);
+	}
+	rcu_read_unlock();
+
+	if (write_space && write_space != gprs_write_space)
+		write_space(sk);
 }
 
 /*
@@ -243,7 +265,7 @@ int gprs_attach(struct sock *sk)
 	static const char ifname[] = "gprs%d";
 	struct gprs_dev *gp;
 	struct net_device *dev;
-	int err;
+	int err, ifindex;
 
 	if (unlikely(sk->sk_type == SOCK_STREAM))
 		return -EINVAL; /* need packet boundaries */
@@ -273,18 +295,22 @@ int gprs_attach(struct sock *sk)
 		err = -EINVAL;
 		goto out_rel;
 	}
-	sk->sk_user_data	= gp;
+	sock_hold(sk);
 	gp->old_state_change	= sk->sk_state_change;
 	gp->old_data_ready	= sk->sk_data_ready;
 	gp->old_write_space	= sk->sk_write_space;
-	sk->sk_state_change	= gprs_state_change;
-	sk->sk_data_ready	= gprs_data_ready;
-	sk->sk_write_space	= gprs_write_space;
+	rcu_assign_sk_user_data(sk, gp);
+	/* Ensure sk_user_data is published before installing callbacks. */
+	smp_wmb();
+	WRITE_ONCE(sk->sk_state_change, gprs_state_change);
+	WRITE_ONCE(sk->sk_data_ready, gprs_data_ready);
+	WRITE_ONCE(sk->sk_write_space, gprs_write_space);
+
+	ifindex = dev->ifindex;
+	WRITE_ONCE(pep_sk(sk)->ifindex, ifindex);
+	netdev_dbg(dev, "attached\n");
 	release_sock(sk);
-	sock_hold(sk);
-
-	printk(KERN_DEBUG"%s: attached\n", dev->name);
-	return dev->ifindex;
+	return ifindex;
 
 out_rel:
 	release_sock(sk);
@@ -294,14 +320,22 @@ out_rel:
 
 void gprs_detach(struct sock *sk)
 {
-	struct gprs_dev *gp = sk->sk_user_data;
-	struct net_device *dev = gp->dev;
+	struct gprs_dev *gp;
+	struct net_device *dev;
 
 	lock_sock(sk);
-	sk->sk_user_data	= NULL;
-	sk->sk_state_change	= gp->old_state_change;
-	sk->sk_data_ready	= gp->old_data_ready;
-	sk->sk_write_space	= gp->old_write_space;
+	gp = sk->sk_user_data;
+	if (!gp) {
+		release_sock(sk);
+		return;
+	}
+	dev = gp->dev;
+
+	WRITE_ONCE(sk->sk_state_change, gp->old_state_change);
+	WRITE_ONCE(sk->sk_data_ready, gp->old_data_ready);
+	WRITE_ONCE(sk->sk_write_space, gp->old_write_space);
+	rcu_assign_sk_user_data(sk, NULL);
+	WRITE_ONCE(pep_sk(sk)->ifindex, 0);
 	release_sock(sk);
 
 	printk(KERN_DEBUG"%s: detached\n", dev->name);
diff --git a/net/phonet/pep.c b/net/phonet/pep.c
index bd1cdd0..b29ee9b 100644
--- a/net/phonet/pep.c
+++ b/net/phonet/pep.c
@@ -768,7 +768,6 @@ static void pep_sock_close(struct sock *sk, long timeout)
 	sk->sk_state = TCP_CLOSE;
 
 	ifindex = pn->ifindex;
-	pn->ifindex = 0;
 	release_sock(sk);
 
 	if (ifindex)
@@ -1044,16 +1043,12 @@ static int pep_setsockopt(struct sock *sk, int level, int optname,
 			err = -EPERM;
 			break;
 		}
+		release_sock(sk);
 		if (val) {
-			release_sock(sk);
 			err = gprs_attach(sk);
-			if (err > 0) {
-				pn->ifindex = err;
+			if (err > 0)
 				err = 0;
-			}
 		} else {
-			pn->ifindex = 0;
-			release_sock(sk);
 			gprs_detach(sk);
 			err = 0;
 		}
@@ -1087,11 +1082,11 @@ static int do_pep_getsockopt(struct sock *sk, int optname, sockopt_t *opt)
 
 	switch (optname) {
 	case PNPIPE_ENCAP:
-		val = pn->ifindex ? PNPIPE_ENCAP_IP : PNPIPE_ENCAP_NONE;
+		val = READ_ONCE(pn->ifindex) ? PNPIPE_ENCAP_IP : PNPIPE_ENCAP_NONE;
 		break;
 
 	case PNPIPE_IFINDEX:
-		val = pn->ifindex;
+		val = READ_ONCE(pn->ifindex);
 		break;
 
 	case PNPIPE_HANDLE:
-- 
2.43.0


