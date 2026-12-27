From: Bin Luo <luob87709@gmail.com>
Date: Sun, 27 Dec 2026 19:01:12 +0800
Subject: [PATCH bpf] unix/bpf: fix wait loop and ingress_skb check in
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
Message-ID: <179836951293.383.12356678661470254797.unix-bpf-wait-data-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798369512; l=4693;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=zvmi+w813hsr4S1S8S3b8SUStEJ/aiD3NISsuCjHF1Y=;
 b=bgrcuSTOj2qyV7K9HjhnG2lj82YveB30nzJyDZGs4ms7HXCryN6W7FYVXTn55fgkQnWzdut3X
 FZRh1JOaFetD4DAlLuD+1H20NMzm9skm41zUbCBaPT/6/0mmqhmQCMH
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
readable, the socket is done receiving, a signal arrives, or the
remaining timeout runs out, and return the proper error code to
unix_bpf_recvmsg().

Fixes: 9825d866ce0d ("af_unix: Implement unix_dgram_bpf_recvmsg()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/unix/unix_bpf.c | 67 ++++++++++++++++++++++++++++-----------------
 1 file changed, 42 insertions(+), 25 deletions(-)

diff --git a/net/unix/unix_bpf.c b/net/unix/unix_bpf.c
index f86ff19..9fcd44e 100644
--- a/net/unix/unix_bpf.c
+++ b/net/unix/unix_bpf.c
@@ -8,31 +8,47 @@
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
+	return READ_ONCE(sk->sk_err) ||
+	       (READ_ONCE(sk->sk_shutdown) & RCV_SHUTDOWN) ||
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
-		return ret;
+	if (!*timeo)
+		return -EAGAIN;
 
 	add_wait_queue(sk_sleep(sk), &wait);
 	sk_set_bit(SOCKWQ_ASYNC_WAITDATA, sk);
-	if (!unix_sk_has_data(sk, psock)) {
+	while (!unix_sk_has_data(sk, psock) && !unix_rx_done(sk)) {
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
@@ -66,29 +82,30 @@ static int unix_bpf_recvmsg(struct sock *sk, struct msghdr *msg,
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

