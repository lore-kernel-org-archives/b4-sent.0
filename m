From: Bin Luo <luob87709@gmail.com>
Date: Mon, 28 Dec 2026 12:21:04 +0800
Subject: [PATCH bpf v2] unix/bpf: fix wait loop and ingress_skb check in
 unix_bpf_recvmsg()
To: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Sitnicki <jakub@cloudflare.com>, 
 Jiayuan Chen <jiayuan.chen@linux.dev>, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, bpf@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-ID: <179843191967.388.7807124409604389024.unix-bpf-wait-data-v2@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798431919; l=5483;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=JxWZWjN9wiozlyWp3vLDNB8YzTSD9ML+U1QIufMy4tI=;
 b=hsO9o2d9bItE8q6FL/SesRw3p35crV94agehKGMpzuzt8JUKaB8I+5W+Jr/5+X9pdlHA3nuKO
 amITpq0nLcdD4CHmhXR4R2+drc5dtvYAAWE/mwkmxABJvDK4go1d5mV
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

unix_msg_wait_data() has several issues when waiting for data on an
AF_UNIX socket in a sockmap:

1. unix_sk_has_data() counts psock->ingress_skb, which sk_msg_recvmsg()
   cannot consume. Worse, because unix_msg_wait_data() leaves ret = 0
   when unix_sk_has_data() is already true on entry, a stalled egress
   redirect in ingress_skb (or data racing in after sk_msg_recvmsg())
   causes unix_msg_wait_data() to skip sleeping and return 0, making a
   blocking recv() fail immediately with -EAGAIN.

2. unix_msg_wait_data() sleeps once with an if instead of looping until
   data arrives, the socket is done receiving, a signal is pending, or
   the timeout expires, and it only checks RCV_SHUTDOWN before waiting.
   As a result, a blocking recv() returns -EAGAIN instead of 0 on peer
   close, -EAGAIN instead of -EINTR/-ERESTARTSYS on a signal, and aborts
   early with -EAGAIN on unrelated wakeups such as unix_write_space().

Stop counting psock->ingress_skb in unix_sk_has_data() (matching
tcp_bpf and vsock_bpf), loop in unix_msg_wait_data() until data is
readable, the socket is done receiving, a socket error or signal
arrives, or the remaining timeout runs out, and return the proper error
code to unix_bpf_recvmsg(). Consume sk->sk_err via sock_error() while
holding u->iolock rather than falling back to __unix_recvmsg() so
concurrent readers cannot race on a transient sk->sk_err and end up
sleeping in __unix_recvmsg() where sockmap ingress data is not visible.

Fixes: 9825d866ce0d ("af_unix: Implement unix_dgram_bpf_recvmsg()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Consume sk->sk_err via sock_error() under u->iolock in
  unix_msg_wait_data() instead of peeking sk->sk_err in unix_rx_done()
  and falling back to __unix_recvmsg(), avoiding a TOCTOU race where a
  second reader could enter __unix_recvmsg() after sk_err is cleared
  and miss subsequent sockmap ingress data (reported by Sashiko AI).
- Link to v1: https://lore.kernel.org/bpf/179836951293.383.12356678661470254797.unix-bpf-wait-data-v1@b4/

 net/unix/unix_bpf.c | 71 ++++++++++++++++++++++++++++++---------------
 1 file changed, 47 insertions(+), 24 deletions(-)

diff --git a/net/unix/unix_bpf.c b/net/unix/unix_bpf.c
index f86ff19..82d6b39 100644
--- a/net/unix/unix_bpf.c
+++ b/net/unix/unix_bpf.c
@@ -8,31 +8,53 @@
 #include "af_unix.h"
 
 #define unix_sk_has_data(__sk, __psock)					\
-		({	!skb_queue_empty(&__sk->sk_receive_queue) ||	\
-			!skb_queue_empty(&__psock->ingress_skb) ||	\
+		({	!skb_queue_empty_lockless(&__sk->sk_receive_queue) || \
 			!list_empty(&__psock->ingress_msg);		\
 		})
 
+/* __unix_recvmsg() doesn't wait in these states. */
+static bool unix_rx_done(struct sock *sk)
+{
+	return (READ_ONCE(sk->sk_shutdown) & RCV_SHUTDOWN) ||
+	       sock_flag(sk, SOCK_DEAD) ||
+	       (sk->sk_type == SOCK_STREAM &&
+		READ_ONCE(sk->sk_state) != TCP_ESTABLISHED);
+}
+
 static int unix_msg_wait_data(struct sock *sk, struct sk_psock *psock,
-			      long timeo)
+			      long *timeo)
 {
 	DEFINE_WAIT_FUNC(wait, woken_wake_function);
 	struct unix_sock *u = unix_sk(sk);
 	int ret = 0;
 
-	if (sk->sk_shutdown & RCV_SHUTDOWN)
-		return 1;
+	if (unix_sk_has_data(sk, psock) || unix_rx_done(sk))
+		return 0;
 
-	if (!timeo)
+	ret = sock_error(sk);
+	if (ret)
 		return ret;
 
+	if (!*timeo)
+		return -EAGAIN;
+
 	add_wait_queue(sk_sleep(sk), &wait);
 	sk_set_bit(SOCKWQ_ASYNC_WAITDATA, sk);
-	if (!unix_sk_has_data(sk, psock)) {
+	while (!unix_sk_has_data(sk, psock) && !unix_rx_done(sk)) {
+		ret = sock_error(sk);
+		if (ret)
+			break;
+		if (!*timeo) {
+			ret = -EAGAIN;
+			break;
+		}
+		if (signal_pending(current)) {
+			ret = sock_intr_errno(*timeo);
+			break;
+		}
 		mutex_unlock(&u->iolock);
-		wait_woken(&wait, TASK_INTERRUPTIBLE, timeo);
+		*timeo = wait_woken(&wait, TASK_INTERRUPTIBLE, *timeo);
 		mutex_lock(&u->iolock);
-		ret = unix_sk_has_data(sk, psock);
 	}
 	sk_clear_bit(SOCKWQ_ASYNC_WAITDATA, sk);
 	remove_wait_queue(sk_sleep(sk), &wait);
@@ -66,29 +88,30 @@ static int unix_bpf_recvmsg(struct sock *sk, struct msghdr *msg,
 		return __unix_recvmsg(sk, msg, len, flags);
 
 	mutex_lock(&u->iolock);
-	if (!skb_queue_empty(&sk->sk_receive_queue) &&
+	if (!skb_queue_empty_lockless(&sk->sk_receive_queue) &&
 	    sk_psock_queue_empty(psock)) {
 		mutex_unlock(&u->iolock);
 		sk_psock_put(sk, psock);
 		return __unix_recvmsg(sk, msg, len, flags);
 	}
 
-msg_bytes_ready:
 	copied = sk_msg_recvmsg(sk, psock, msg, len, flags);
 	if (!copied) {
-		long timeo;
-		int data;
-
-		timeo = sock_rcvtimeo(sk, flags & MSG_DONTWAIT);
-		data = unix_msg_wait_data(sk, psock, timeo);
-		if (data) {
-			if (!sk_psock_queue_empty(psock))
-				goto msg_bytes_ready;
-			mutex_unlock(&u->iolock);
-			sk_psock_put(sk, psock);
-			return __unix_recvmsg(sk, msg, len, flags);
-		}
-		copied = -EAGAIN;
+		long timeo = sock_rcvtimeo(sk, flags & MSG_DONTWAIT);
+
+		do {
+			copied = unix_msg_wait_data(sk, psock, &timeo);
+			if (copied)
+				break;
+
+			if (sk_psock_queue_empty(psock)) {
+				mutex_unlock(&u->iolock);
+				sk_psock_put(sk, psock);
+				return __unix_recvmsg(sk, msg, len, flags);
+			}
+
+			copied = sk_msg_recvmsg(sk, psock, msg, len, flags);
+		} while (copied == 0);
 	}
 	mutex_unlock(&u->iolock);
 	sk_psock_put(sk, psock);

