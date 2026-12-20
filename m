From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Sun, 20 Dec 2026 03:39:24 -0500
Subject: [PATCH RFC net v6 09/10] net/iucv: decrement pendings when a
 pending frame's transmit fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-b4-disp-d4e86ca3-v6-9-fdf21043a3b3@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755956; l=5881;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=jnAu2xyiO8UCwpFbItjbXE8ed2f5BCzjGOuvGb0PX+g=;
 b=mbjZSno956M3UftgRqU4Xp54I2vDt3wbirBoIGTc5/XF02whRNPPGXkrCNELHL6XROJvvlMdX
 z5R/RmBVhEVCifY775K39AdcXDnIHLSGwiwxgXVPKHrZQv8e+ASqus3
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the HiperSockets device keeps a frame for later, qeth reports
TX_NOTIFY_PENDING and af_iucv counts the frame in iucv->pendings:
sendmsg() sends nothing while that count is above zero. Only
TX_NOTIFY_DELAYED_OK takes the count down, so a pending frame that then
fails leaves it up. A connected socket is disconnected by the error
anyway. But a failed SYN leaves the socket IUCV_BOUND: once a later
connect() connects it, sendmsg() returns -EAGAIN, at once or after the
send timeout, or blocks without one, and poll() reports no EPOLLOUT.

Take the count down for the two delayed error notifications as well,
and wake a sender that waits for it, as TX_NOTIFY_DELAYED_OK does. Do
both after the state change, so that a sender woken there finds the
socket already disconnected and sends nothing behind the failed frame.
A pending frame that qeth gives up on when it drains its queues is
reported as TX_NOTIFY_GENERALERROR and is still not counted down.

Fixes: 3881ac441f64 ("af_iucv: add HiperSockets transport")
Fixes: 800c5eb7b5eb ("af_iucv: change net_device handling for HS transport")
Cc: stable@vger.kernel.org # 6.18.x
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
v6:
- once the count reaches zero, the two delayed error notifications wake
  a sender that waits for it, as TX_NOTIFY_DELAYED_OK does. Hidayath
  asked for this [4] after the AI review of v5. v5 took the count down
  with no wake, so such a sender slept until its send timeout or another
  wake-up
- the count goes down after the state change, not before it. In v5 a
  sender that came in between found the socket still connected and
  sent behind the frame that failed (shown below with a delay held
  there)
- the commit message now says that the count-down wakes a sender and
  follows the state change; its first paragraph is shorter
- Hidayath's Tested-by is not carried, since the code changed
v5: https://lore.kernel.org/netdev/20261203-b4-disp-8029c32d-v5-9-0bce531e20d0@proton.me/
AI review of v5 9/10: https://lore.kernel.org/all/sashiko-outbox-250970@kernel.org/

Tested on the emulated setup in the cover letter. The adapter is told
to report a frame as pending and to end it later with completion code
16 or 1, which qeth turns into TX_NOTIFY_DELAYED_UNREACHABLE or
TX_NOTIFY_DELAYED_GENERALERROR.

- The count. The SYN is reported pending, connect() times out, the SYN
  then fails with code 16, and a second connect() connects the socket.
  A byte sent with a 1 s send timeout goes out on v5 and v6. On net,
  and on v6 without the count-down, send() returns -EAGAIN at the
  timeout. No delay is added to the kernel for this one.
- The wake. The SYN is held pending, and a SYN|ACK sent by the test
  connects the socket meanwhile. A sender then waits on the count with
  3000 bytes and a 2 s send timeout, and the SYN fails with code 16. A
  test kernel makes the notification read the socket's state from
  before it connected, the stale read the AI review describes. v6 sends
  well before the timeout. v5, and v6 without the wake, send only when
  the timeout ends. net, and v6 without the count-down, return -EAGAIN.
  This shows the wake on that test kernel only, not on a real
  interleaving.
- The order. A data frame is pending and then fails with code 1, and a
  test kernel holds the notification for 300 ms right after the count
  goes down. On v6 the socket is already disconnected during the hold:
  a sender that was parked returns -ECONNRESET, one that starts during
  the hold -ENOTCONN, and the peer gets nothing. v5 does the same for
  the parked sender, but one that starts during the hold sends its
  record, and the peer reads it without the failed one. With the
  count-down and the wake moved ahead of the state change, v6 does that
  for both senders.
- The filter. v6 with the count-down on every error notification, not
  only on the two delayed ones, takes the count below zero after an
  immediate error on a SYN. When a data frame is pending later, poll()
  then reports EPOLLOUT and the next send() returns before that frame
  completes. v6 reports no EPOLLOUT there, and that send() waits.
- A pending frame that completes with TX_NOTIFY_DELAYED_OK: the parked
  sender is woken and sends after it, on every kernel.

By inspection, not in the tests run for v6: on net, after a failed
pending SYN, sendmsg() on the connected socket returns -EAGAIN at once
when non-blocking and blocks with no send timeout, and poll() reports
no EPOLLOUT. The last sentence of the commit message, on the frames qeth
drains, is by inspection too. v6 gives v5's result in the test of that
case, a device recovery (cover letter), which v5's notes describe.

I can't tell whether a real device reports a SYN as pending and then
fails it. If it does not, the patch changes nothing that can be seen:
a SYN that fails is then never counted, and on a connected socket the
error disconnects it and the count is not read again.

[n]: the references of the cover letter.
---
 net/iucv/af_iucv.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/net/iucv/af_iucv.c b/net/iucv/af_iucv.c
index 60e3f73109f4..4b1bf00cf2cd 100644
--- a/net/iucv/af_iucv.c
+++ b/net/iucv/af_iucv.c
@@ -2744,6 +2744,14 @@ static void afiucv_hs_callback_txnotify(struct sock *sk, enum iucv_tx_notify n)
 			sk->sk_state = IUCV_DISCONN;
 			sk->sk_state_change(sk);
 		}
+		/* Counted when the device reported the frame as pending.
+		 * Taken down after the state change: a sender woken here
+		 * must not send behind the frame that failed.
+		 */
+		if ((n == TX_NOTIFY_DELAYED_UNREACHABLE ||
+		     n == TX_NOTIFY_DELAYED_GENERALERROR) &&
+		    atomic_dec_return(&iucv->pendings) <= 0)
+			iucv_sock_wake_msglim(sk);
 	}
 
 	if (sk->sk_state == IUCV_CLOSING) {

-- 
2.56.1

