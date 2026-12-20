From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 20 Dec 2026 03:39:25 -0500
Subject: [PATCH RFC net v6 10/10] net/iucv: forget a SYN that the device
 reports unreachable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-b4-disp-d4e86ca3-v6-10-fdf21043a3b3@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755956; l=6683;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=wgArP5A33jmUPNmf4+XOS9RSl8AfbZGll/FjrWNmqBM=;
 b=YyD/DRZMD/1Y8rIX8X13t8RwEHwAWhw139iUusWeTvd0b+6RN95hl5vfM2wvmQp4s01OG/Zmd
 Eo1nwDa0w6vDwtawkHa8t+XpaYrTsrs716dqfVx1aveCm/jN6VziFH7
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a HiperSockets device cannot reach the target of a frame, qeth
reports TX_NOTIFY_UNREACHABLE, or its delayed form. af_iucv acts on it
only for a connected socket: for a SYN, connect() waits at least until
its timeout and returns -EAGAIN. And since a HiperSockets socket now
sends only one SYN ("net/iucv: record that a HiperSockets socket sent
its SYN"), a later connect() on it sends nothing and waits again.

Clear syn_sent when the SYN is reported unreachable: a socket in
IUCV_BOUND has sent no other frame. The next connect() sends a new SYN,
and SO_MSGLIMIT can be set before it; the connect() that sent the first
one still waits at least until its timeout. Other transmit errors
leave the flag set: they do not say whether the peer got the SYN, and a
second SYN could make a second child. The flag is now written outside
the socket lock too: read it with READ_ONCE() where the owner reads it.

Cc: stable@vger.kernel.org # 6.18.x, with the whole series
Tested-by: Hidayath Khan <hidayath@linux.ibm.com>
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
v6:
- no code change; Tested-by from Hidayath, who ran a connect() to a
  user ID that does not exist [8]. The device reported the target
  unreachable, and in 12 of 12 cycles, across two builds, SO_MSGLIMIT
  was accepted again right after the connect() timed out. The same
  socket connected again once the peer was back
- v5's notes said that the connect() that sent the SYN is not woken by
  the notification. It is: by the free of the SYN on every kernel,
  through sk_write_space(), and with this series, for a SYN first
  reported as pending, by 9/10's wake too. After that wake-up,
  __iucv_sock_wait() no longer sleeps, as it prepares its wait only
  once (Hidayath's report [15]), so the call polls until its timeout
  and comes back late. With a 1 s send timeout and the SYN failing
  during the call, connect() returned -EAGAIN after about 1.3 to 1.4 s
  on v5 and v6, and 2.3 s on net, busy for most of that time. So the
  commit message now says that connect() waits "at least" until its
  timeout, and it is shorter
v5: https://lore.kernel.org/netdev/20261203-b4-disp-8029c32d-v5-10-0bce531e20d0@proton.me/
AI review of v5 10/10: https://lore.kernel.org/all/sashiko-outbox-250971@kernel.org/

checkpatch asks for a Fixes: tag because of the stable line. There is
none to give: what this patch repairs comes with 1/10, and on net
without 1/10 it changes nothing a caller can see.

The code of this patch is the same in v6. In the tests run for v6 it
runs as part of the series: two tests in the 9/10 notes connect the same
socket again after a delayed or an immediate unreachable report on its
SYN, with one child at the listener. v6 gives v5's result in v5's
default, z/VM and opt-in tests (cover letter). v5's notes (link above)
have the tests of this patch.

By inspection: a socket in IUCV_BOUND has sent no frame but its SYN, so
the report is about the SYN. Every other frame goes out only on a
socket that is or was connected, and no socket goes back to IUCV_BOUND.

The AI review of v5 raised four races on this patch. They stay as they
are: by inspection, each gives a peer on the LAN nothing it cannot
already do on net with frames of its own [6].

Not changed: a SYN that the device delivered and nobody answered, or
one lost with no report, still leaves a socket that cannot connect
again [9][10].

[n]: the references of the cover letter.
---
 net/iucv/af_iucv.c | 22 +++++++++++++++-------
 1 file changed, 15 insertions(+), 7 deletions(-)

diff --git a/net/iucv/af_iucv.c b/net/iucv/af_iucv.c
index 4b1bf00cf2cd..f65c7d110f8b 100644
--- a/net/iucv/af_iucv.c
+++ b/net/iucv/af_iucv.c
@@ -93,8 +93,8 @@ static void afiucv_hs_fin(struct sock *sk)
  * @mask:	the AF_IUCV_PEND_* bits to apply
  *
  * A socket closed meanwhile takes none. The test is SOCK_ZAPPED, since
- * __iucv_sock_close() leaves IUCV_BOUND as it is. A socket whose SYN could
- * not be sent after all takes no reply to it.
+ * __iucv_sock_close() leaves IUCV_BOUND as it is. A socket that has no SYN
+ * out takes no reply to one.
  *
  * Context: Process context, under sk_lock.slock.
  */
@@ -106,7 +106,7 @@ static void afiucv_hs_apply(struct sock *sk, u8 mask)
 	iucv->hs_pending &= ~pending;
 	if (sock_flag(sk, SOCK_ZAPPED))
 		return;
-	if (!iucv->syn_sent)
+	if (!READ_ONCE(iucv->syn_sent))
 		pending &= ~AF_IUCV_PEND_SYNREPLY;
 	if ((pending & AF_IUCV_PEND_SYNACK) && sk->sk_state == IUCV_BOUND)
 		afiucv_hs_synack(sk, iucv->hs_pending_window);
@@ -930,8 +930,8 @@ static int iucv_sock_connect(struct socket *sock, struct sockaddr_unsized *addr,
 
 	lock_sock(sk);
 
-	/* A HiperSockets socket sends one SYN: wait for the reply to it */
-	if (iucv->syn_sent) {
+	/* The SYN is out: wait for the reply to it */
+	if (READ_ONCE(iucv->syn_sent)) {
 		err = 0;
 		if (memcmp(iucv->dst_user_id, sa->siucv_user_id, 8) ||
 		    memcmp(iucv->dst_name, sa->siucv_name, 8))
@@ -1819,7 +1819,7 @@ static int iucv_sock_setsockopt(struct socket *sock, int level, int optname,
 		switch (sk->sk_state) {
 		case IUCV_BOUND:
 			/* the SYN gave the peer msglimit as its window */
-			if (iucv->syn_sent) {
+			if (READ_ONCE(iucv->syn_sent)) {
 				rc = -EINVAL;
 				break;
 			}
@@ -2339,7 +2339,7 @@ static int afiucv_hs_callback_rx(struct sock *sk, struct sk_buff *skb)
  * as it is. A frame finds such a socket only if it was looked up before
  * close() cleared hs_dev. A SYN is one outside IUCV_LISTEN; a full accept
  * queue is not tested here. A SYN|ACK or SYN|FIN is one outside IUCV_BOUND
- * or for a socket that sent no SYN.
+ * or for a socket that has no SYN out.
  * A FIN, data, SHT or WIN frame is one unless the socket is connected or a
  * recorded SYN|ACK is about to connect it. Data, SHT and WIN are strays too
  * once the peer's FIN is recorded: the socket stays IUCV_CONNECTED until
@@ -2743,6 +2743,14 @@ static void afiucv_hs_callback_txnotify(struct sock *sk, enum iucv_tx_notify n)
 		if (sk->sk_state == IUCV_CONNECTED) {
 			sk->sk_state = IUCV_DISCONN;
 			sk->sk_state_change(sk);
+		} else if ((n == TX_NOTIFY_UNREACHABLE ||
+			    n == TX_NOTIFY_DELAYED_UNREACHABLE) &&
+			   sk->sk_state == IUCV_BOUND) {
+			/* An IUCV_BOUND socket has sent nothing but its SYN.
+			 * Forget a SYN that is reported unreachable: the next
+			 * connect() sends another.
+			 */
+			WRITE_ONCE(iucv->syn_sent, false);
 		}
 		/* Counted when the device reported the frame as pending.
 		 * Taken down after the state change: a sender woken here

-- 
2.56.1

