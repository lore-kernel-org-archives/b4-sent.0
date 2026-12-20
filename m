From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 20 Dec 2026 03:39:16 -0500
Subject: [PATCH RFC net v6 01/10] net/iucv: record that a HiperSockets
 socket sent its SYN
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-b4-disp-d4e86ca3-v6-1-fdf21043a3b3@proton.me>
References: <20261220-b4-disp-d4e86ca3-v6-0-fdf21043a3b3@proton.me>
In-Reply-To: <20261220-b4-disp-d4e86ca3-v6-0-fdf21043a3b3@proton.me>
To: Willem de Bruijn <willemb@google.com>, 
 Hidayath Khan <hidayath@linux.ibm.com>, 
 Alexandra Winter <wintera@linux.ibm.com>, 
 "David S. Miller" <davem@davemloft.net>, Paolo Abeni <pabeni@redhat.com>, 
 Jakub Kicinski <kuba@kernel.org>, Eric Dumazet <edumazet@kernel.org>
Cc: linux-kernel@vger.kernel.org, Nagamani PV <nagamani@linux.ibm.com>, 
 Thorsten Winkler <twinkler@linux.ibm.com>, Simon Horman <horms@kernel.org>, 
 linux-s390@vger.kernel.org, netdev@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755956; l=6054;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=1LEFn1rgP2+iktONZ2TH2EC6OTDRppwUR7Fbdas2Q8w=;
 b=jpkm0Lw0S0UVmCdYJRSIC1AU0IUM4hYVCramXjdz4VXyXzYC9yufoHmRzE6DD7/WKwIXuiewQ
 KNC6r7QPhgVAP/mYZyCpy0oLFbuYy8IKPox+Bbl4QWN2VfcksOoF5tL
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A HiperSockets socket is IUCV_BOUND from bind() until the SYN|ACK
arrives. The sk_state is the same whether or not a SYN has already been
sent. This leads to the following problems:

- SO_MSGLIMIT is accepted after the SYN carried msglimit to the peer as
  the receive window, while recvmsg() counts the frames it reads against
  the new value. When the limit is lowered, a peer that keeps to its
  window has the socket closed on it once the receive buffer is full and
  frames wait in backlog_skb_q: WARN_ON(), -EFAULT, the rest of the
  stream lost. When it is raised far enough, no window update is sent
  and the peer's writer waits for one that only a data frame from us
  would carry.
- A later connect() sends another SYN: one restarted after a signal, or
  one that follows a non-blocking or timed-out connect(). The listener
  makes a second child with the same names.
- A SYN|ACK or SYN|FIN is accepted by a socket that sent no SYN.

Record that the SYN was handed to the device. From then on SO_MSGLIMIT
fails with -EINVAL, as on a connected socket, and connect() sends no
other SYN: it waits for the reply to the first, or fails with -EALREADY
if it names another peer. A SYN|ACK or SYN|FIN for a socket that sent no
SYN is dropped. A SYN that was not sent records nothing.

Fixes: 3881ac441f64 ("af_iucv: add HiperSockets transport")
Fixes: 800c5eb7b5eb ("af_iucv: change net_device handling for HS transport")
Suggested-by: Alexandra Winter <wintera@linux.ibm.com>
Cc: stable@vger.kernel.org # 6.18.x
Tested-by: Alexandra Winter <wintera@linux.ibm.com>
Tested-by: Hidayath Khan <hidayath@linux.ibm.com>
Reviewed-by: Alexandra Winter <wintera@linux.ibm.com>
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
v6: the first paragraph of the commit message is in Alexandra's words
[7]; no code change. Tested-by and Reviewed-by from Alexandra [7],
Tested-by from Hidayath [8].
v5: https://lore.kernel.org/netdev/20261203-b4-disp-8029c32d-v5-1-0bce531e20d0@proton.me/
v4: https://lore.kernel.org/netdev/20261114-b4-disp-fc0634a3-v4-1-f96c506447ce@proton.me/

Alexandra saw both SO_MSGLIMIT cases and the second SYN after a
non-blocking connect() go away with this patch [7]. On Hidayath's z/VM
guest, v5 had no -EFAULT and refused the option with the SYN still
unanswered in 128 of 130 cycles, while net-next returned -EFAULT in 472
of 535 [8]. v5's notes (link above) have the tests of this patch. Its
code is the same in v6, and v6 gives v5's result in v5's default, z/VM
and opt-in tests (cover letter).

What this patch costs, as in v5: a socket whose SYN got no reply cannot
connect again. 10/10 gives the retry back when the device reports the
SYN unreachable. A SYN that was delivered and not answered, or lost with
no report, still needs a new socket.

[n]: the references of the cover letter.
---
 include/net/iucv/af_iucv.h |  1 +
 net/iucv/af_iucv.c         | 30 +++++++++++++++++++++++++++---
 2 files changed, 28 insertions(+), 3 deletions(-)

diff --git a/include/net/iucv/af_iucv.h b/include/net/iucv/af_iucv.h
index df85d19fbf84..ecddce19dcb2 100644
--- a/include/net/iucv/af_iucv.h
+++ b/include/net/iucv/af_iucv.h
@@ -130,6 +130,7 @@ struct iucv_sock {
 	u8			flags;
 	u16			msglimit;
 	u16			msglimit_peer;
+	bool			syn_sent;	/* HiperSockets: our SYN left */
 	atomic_t		skbs_in_xmit;
 	atomic_t		msg_sent;
 	atomic_t		msg_recv;
diff --git a/net/iucv/af_iucv.c b/net/iucv/af_iucv.c
index ce13fe3c85b5..0c69fd661431 100644
--- a/net/iucv/af_iucv.c
+++ b/net/iucv/af_iucv.c
@@ -255,11 +255,17 @@ static int afiucv_hs_send(struct iucv_message *imsg, struct sock *sock,
 			phs_hdr->flags = phs_hdr->flags | AF_IUCV_FLAG_WIN;
 	}
 
+	/* Set before the transmit: the reply can be in before it returns */
+	if (flags == AF_IUCV_FLAG_SYN)
+		WRITE_ONCE(iucv->syn_sent, true);
+
 	atomic_inc(&iucv->skbs_in_xmit);
 	err = dev_queue_xmit(skb);
 	if (net_xmit_eval(err)) {
 		atomic_dec(&iucv->skbs_in_xmit);
 		atomic_add(confirm_recv, &iucv->msg_recv);
+		if (flags == AF_IUCV_FLAG_SYN)
+			WRITE_ONCE(iucv->syn_sent, false);
 	}
 	return net_xmit_eval(err);
 
@@ -770,6 +776,15 @@ static int iucv_sock_connect(struct socket *sock, struct sockaddr_unsized *addr,
 
 	lock_sock(sk);
 
+	/* A HiperSockets socket sends one SYN: wait for the reply to it */
+	if (iucv->syn_sent) {
+		err = 0;
+		if (memcmp(iucv->dst_user_id, sa->siucv_user_id, 8) ||
+		    memcmp(iucv->dst_name, sa->siucv_name, 8))
+			err = -EALREADY;
+		goto sent;
+	}
+
 	/* Set the destination information */
 	memcpy(iucv->dst_user_id, sa->siucv_user_id, 8);
 	memcpy(iucv->dst_name, sa->siucv_name, 8);
@@ -778,6 +793,7 @@ static int iucv_sock_connect(struct socket *sock, struct sockaddr_unsized *addr,
 		err = iucv_send_ctrl(sock->sk, AF_IUCV_FLAG_SYN);
 	else
 		err = afiucv_path_connect(sock, addr);
+sent:
 	if (err)
 		goto done;
 
@@ -1544,8 +1560,14 @@ static int iucv_sock_setsockopt(struct socket *sock, int level, int optname,
 		break;
 	case SO_MSGLIMIT:
 		switch (sk->sk_state) {
-		case IUCV_OPEN:
 		case IUCV_BOUND:
+			/* the SYN gave the peer msglimit as its window */
+			if (iucv->syn_sent) {
+				rc = -EINVAL;
+				break;
+			}
+			fallthrough;
+		case IUCV_OPEN:
 			if (val < 1 || val > U16_MAX)
 				rc = -EINVAL;
 			else
@@ -1947,7 +1969,8 @@ static int afiucv_hs_callback_synack(struct sock *sk, struct sk_buff *skb)
 {
 	struct iucv_sock *iucv = iucv_sk(sk);
 
-	if (!iucv || sk->sk_state != IUCV_BOUND) {
+	if (!iucv || sk->sk_state != IUCV_BOUND ||
+	    !READ_ONCE(iucv->syn_sent)) {
 		kfree_skb(skb);
 		return NET_RX_SUCCESS;
 	}
@@ -1968,7 +1991,8 @@ static int afiucv_hs_callback_synfin(struct sock *sk, struct sk_buff *skb)
 {
 	struct iucv_sock *iucv = iucv_sk(sk);
 
-	if (!iucv || sk->sk_state != IUCV_BOUND) {
+	if (!iucv || sk->sk_state != IUCV_BOUND ||
+	    !READ_ONCE(iucv->syn_sent)) {
 		kfree_skb(skb);
 		return NET_RX_SUCCESS;
 	}

-- 
2.56.1

