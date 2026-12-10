MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tls-rxlist-rmem-v4-1-444a3b8aec19@certik.com>
X-B4-Tracking: v=1; b=H4sIAOjvGmsC/yWMywrCMBBFf6XM2oG0PhB/RVxM0omNpInMpFIo/
 XcTXZ7DvWcDZQmscOs2EP4EDTlVOB06cBOlJ2MYK8Nghks/9AZLVJQ1Bi0oM89IZ+/IHq/ek4H
 6egv7sP6Kd0hc4PGXutgXu9JabWZJGa1QclNTymksOUdsHvb9Cw7fPSCYAAAA
X-Change-ID: 20261210-tls-rxlist-rmem-a5fcab38ffa0
From: Dickson Wu <dickson.wu@certik.com>
Date: Thu, 10 Dec 2026 18:29:56 +0000
Subject: [PATCH net v4] tls: charge decrypted records held on rx_list to
 the socket
To: netdev@vger.kernel.org
Cc: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Sabrina Dubroca <sd@queasysnail.net>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Neal Cardwell <ncardwell@google.com>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Vakul Garg <vakul.garg@nxp.com>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 security@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796927464; l=20770;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=BkmOtut4BWe5zR7VkJa0aUQG9KEY415BxUg99bBRP/M=;
 b=SoLjK3732+y/Dwm/vb6p6C+Xy/j8e6dgYNIQzIQyjXhym9pZQt5m9dBAEpLzI7cjHho4dqY0a
 gy6TE2fAVhAAYD/5PLd/Yjj/L9woGBDkql1cjj7hXmG5m3amLq/rUEw
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSG_PEEK can leave decrypted records on rx_list after TLS has consumed
their encrypted TCP skbs. The cleartext skbs have no socket owner, so
the memory they hold is not charged to the socket, the TCP memory
counters or the reader's memcg. A single peek with a large length keeps
decrypting and pinning records while TCP reopens the window for more,
which can drive a global OOM that kills processes in other cgroups.

Charge a newly decrypted skb to the socket when it is retained on
rx_list. Reject a normal receive reservation if that skb's truesize
would cross sk_rcvbuf, even if sk_rmem_schedule() could charge more.
Force one charge for the already decrypted record on failure, then
stop decrypting. No normal rx_list charge crosses sk_rcvbuf, and only
one record can be force-charged before repeated peeks stop. A blocking
MSG_PEEK or MSG_PEEK | MSG_WAITALL can return short at this
bound while encrypted input remains queued. Later peeks retry the
reservation, so they can progress once memory becomes available or
the receive buffer grows; consuming rx_list also clears the forced
marker.

If forcing that record would take the signed sk_rmem_alloc counter
past INT_MAX, leave it as the one unowned retained exception. Retry
charging an unowned list head or tail before any further marked peek
and stop while it cannot be charged. The marked-peek reservation also
checks INT_MAX, so the socket counter never wraps from this charge path.

Synchronous readers that consume full records do not retain the
cleartext skb. With async crypto, normally reserved records can be
queued briefly before the same call drains them. Stop and drain when
charged rx_list memory reaches sk_rcvbuf, so a blocking reader does
not wait for a record that cannot arrive. If a non-peek async record
cannot be reserved, drain it without forcing and resume the read;
charge it only if an error leaves it on rx_list. Account bytes copied
before that retry so a later async error cannot hide them from the
caller. Reclaim any unused speculative receive reservation on exit.

A failed transient reservation stops decryption immediately, so only
the newest list tail can be unowned at reader exit. Charge at most that
one tail if an async error leaves it retained.

Clear the forced marker when splice or read_sock frees the last list
record, so a later partially retained record starts with fresh state.

tls_sw_splice_read() and tls_sw_read_sock() can also put a newly
decrypted record back at the head of rx_list after a partial read, so
charge those insertions too. An skb that was charged when it was first
retained keeps that charge when it is dequeued and requeued, and is not
charged again.

Send a TCP window update when charged rx_list memory is released.
Without this, a reader can drain a peeked list and wait for a zero-window
probe before the sender resumes. Export __tcp_cleanup_rbuf() for modular
TLS so it can send this ACK without receive-queue dequeue bookkeeping.

Export sk_forced_mem_schedule() so TLS built as a module can use it,
and add splice and window-update selftests for retained records. The
window test drains only retained list bytes with a bounded read, then
checks the sender's advertised window before decrypting another record.

Fixes: 692d7b5d1f91 ("tls: Fix recvmsg() to be able to peek across multiple records")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v4:
- Address Sashiko's receive-buffer finding: reject a normal rx_list
  charge that would cross sk_rcvbuf, allowing at most one forced record.
- Guard the signed receive counter at INT_MAX; keep an unchargeable
  record marked and retry either list end before another peek decrypts.
- Address Sashiko's persistent-peek finding: recheck capacity and
  reserve before decrypting after a forced peek; reclaim unused reserve.
- Address Sashiko's async-reader finding: drain rx_list when its charge
  reaches sk_rcvbuf instead of waiting for another encrypted record.
- Address Sashiko's async-retry finding: fold decrypted bytes into
  copied before retrying, so a later error preserves the first count.
- Adapt peek_window_update to drain only retained bytes under a receive
  timeout and check the advertised window before decrypting more data.
- v3: https://lore.kernel.org/r/20261207-ktls-peek-v3b-v3-1-f66fecf64a8d@certik.com

Changes in v3:
- Address the AI review forwarded by Paolo Abeni: bound forced charges
  across peeks, reopen the TCP window after freeing charged records,
  and continue async non-peek reads after transient records drain.
- Export __tcp_cleanup_rbuf() for modular TLS, charge at most the newest
  unowned tail on async error, and clear the forced marker when splice
  or read_sock empties the list.
- Add the peek_window_update selftest.

Changes in v2:
- Also charge the records that tls_sw_splice_read() and
  tls_sw_read_sock() put back at the head of rx_list. v1 charged only
  the recvmsg insertions.
- Don't charge an skb again when it is requeued with its charge.
- Add a splice_requeue_rmem test to tools/testing/selftests/net/tls.c.

v2: https://lore.kernel.org/r/20261128-ktls-peek-v2c-v2-1-93d0d386a693@certik.com
v1: https://lore.kernel.org/r/20261127-ktls-peek-v1-1-244836f9f89e@certik.com

Tested: net/main a4aecf38d4ea, x86_64 UML with KASAN and memcg.
- CONFIG_TLS=y and CONFIG_TLS=m built W=1 without new warnings; the
  module passed modpost, loaded, and passed peek_window_update.
- The built-in TLS selftest suite passed 991/991, including splice and
  window cases. No KASAN, BUG or WARNING report occurred.
- One peek over 2048 one-byte TLS 1.3 records left sk_rmem_alloc at
  10354688 on v3 and 266277 on v4, with sk_rcvbuf=262144; stock
  reported 0. With 2 bytes of receive-buffer room, the next record
  left sk_rmem_alloc=11118 against sk_rcvbuf=6064; the overrun was
  5054 bytes versus a measured 5056-byte record charge. A repeated
  peek left both the byte count and charge unchanged.
- After a zero-window peek, reading only the 81920 retained bytes
  reopened a 58368-byte sender window in 0 ms.
- A blocked peek advanced from 147456 to 524288 bytes after SO_RCVBUF
  increased. A 64 MiB peek/read transfer preserved all data.
- A root guest set SO_RCVBUFFORCE to report sk_rcvbuf=2147483646;
  repeated peeks reached 15846752 bytes of sk_rmem_alloc,
  which stayed positive.

Not covered: the selected UML TLS AEAD was synchronous, so the async
non-peek path was reviewed from code but not exercised. TLS device
offload, the in-kernel tls_sw_read_sock() caller and a dedicated
tcp_mem[2] limit run were not exercised. The 2 GiB counter edge was
not reachable in the 768 MiB UML guest; its arithmetic was reviewed
from code.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 include/net/tls.h                 |   1 +
 net/ipv4/tcp.c                    |   2 +
 net/tls/tls_sw.c                  | 147 +++++++++++++++++++++++++++---
 tools/testing/selftests/net/tls.c | 100 ++++++++++++++++++++
 4 files changed, 237 insertions(+), 13 deletions(-)

diff --git a/include/net/tls.h b/include/net/tls.h
index 0b001b8ab1..c89d5a89f0 100644
--- a/include/net/tls.h
+++ b/include/net/tls.h
@@ -138,6 +138,7 @@ struct tls_sw_context_rx {
 	u8 async_capable:1;
 	u8 zc_capable:1;
 	u8 reader_contended:1;
+	u8 rx_list_forced:1;
 	bool key_update_pending;
 	u8 empty_run;
 
diff --git a/net/ipv4/tcp.c b/net/ipv4/tcp.c
index 80de376a9d..c970a22913 100644
--- a/net/ipv4/tcp.c
+++ b/net/ipv4/tcp.c
@@ -925,6 +925,7 @@ void sk_forced_mem_schedule(struct sock *sk, int size)
 
 	sk_memory_allocated_add(sk, amt);
 }
+EXPORT_SYMBOL_GPL(sk_forced_mem_schedule);
 
 struct sk_buff *tcp_stream_alloc_skb(struct sock *sk, gfp_t gfp,
 				     bool force_schedule)
@@ -1615,6 +1616,7 @@ void __tcp_cleanup_rbuf(struct sock *sk, int copied)
 		tcp_send_ack(sk);
 	}
 }
+EXPORT_SYMBOL_GPL(__tcp_cleanup_rbuf);
 
 void tcp_cleanup_rbuf(struct sock *sk, int copied)
 {
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index 5f02d03a2d..37fbc99074 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -1668,7 +1668,7 @@ static void tls_rx_rec_done(struct tls_sw_context_rx *ctx)
  * true. Further, the records are removed from the rx_list if it is not a peek
  * case and the record has been consumed completely.
  */
-static int process_rx_list(struct tls_sw_context_rx *ctx,
+static int process_rx_list(struct sock *sk, struct tls_sw_context_rx *ctx,
 			   struct msghdr *msg,
 			   u8 *control,
 			   size_t skip,
@@ -1679,6 +1679,7 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	struct sk_buff *skb = skb_peek(&ctx->rx_list);
 	struct tls_msg *tlm;
 	ssize_t copied = 0;
+	bool freed = false;
 	int err;
 
 	while (skip && skb) {
@@ -1737,6 +1738,7 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 
 		if (!is_peek) {
 			__skb_unlink(skb, &ctx->rx_list);
+			freed |= !!skb->sk;
 			consume_skb(skb);
 		}
 
@@ -1745,6 +1747,8 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	err = 0;
 
 out:
+	if (freed)
+		__tcp_cleanup_rbuf(sk, 1);
 	return copied ? : err;
 more:
 	if (more)
@@ -1840,6 +1844,68 @@ static void tls_rx_reader_unlock(struct sock *sk, struct tls_sw_context_rx *ctx)
 	release_sock(sk);
 }
 
+static bool tls_rx_list_charge(struct sock *sk, struct tls_sw_context_rx *ctx,
+			       struct sk_buff *skb, bool retain)
+{
+	unsigned int rmem, rcvbuf, size;
+	bool failed, overflow;
+
+	if (skb->sk)
+		return false;
+
+	rmem = atomic_read(&sk->sk_rmem_alloc);
+	rcvbuf = READ_ONCE(sk->sk_rcvbuf);
+	size = skb->truesize;
+	overflow = size > INT_MAX || rmem > INT_MAX - size;
+	failed = overflow || rmem >= rcvbuf || size > rcvbuf - rmem ||
+		 !sk_rmem_schedule(sk, skb, size);
+	if (failed) {
+		if (retain) {
+			ctx->rx_list_forced = 1;
+			if (overflow)
+				return true;
+			sk_forced_mem_schedule(sk, size);
+		} else {
+			return true;
+		}
+	}
+	skb_set_owner_r(skb, sk);
+	return failed;
+}
+
+static bool tls_rx_list_add(struct sock *sk, struct tls_sw_context_rx *ctx,
+			    struct sk_buff *skb, bool head, bool retain)
+{
+	bool failed = tls_rx_list_charge(sk, ctx, skb, retain);
+
+	if (head)
+		__skb_queue_head(&ctx->rx_list, skb);
+	else
+		__skb_queue_tail(&ctx->rx_list, skb);
+
+	return failed;
+}
+
+static void tls_rx_list_charge_tail(struct sock *sk, struct tls_sw_context_rx *ctx)
+{
+	struct sk_buff *skb = skb_peek_tail(&ctx->rx_list);
+
+	if (skb && !skb->sk)
+		tls_rx_list_charge(sk, ctx, skb, true);
+}
+
+static void tls_rx_list_free(struct sock *sk, struct tls_sw_context_rx *ctx,
+			     struct sk_buff *skb)
+{
+	bool charged = !!skb->sk;
+
+	consume_skb(skb);
+	if (charged)
+		__tcp_cleanup_rbuf(sk, 1);
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
+}
+
 int tls_sw_recvmsg(struct sock *sk,
 		   struct msghdr *msg,
 		   size_t len,
@@ -1861,6 +1927,7 @@ int tls_sw_recvmsg(struct sock *sk,
 	bool is_peek = flags & MSG_PEEK;
 	bool rx_more = false;
 	bool released = true;
+	bool async_retry = false;
 	bool zc_capable;
 
 	if (unlikely(flags & MSG_ERRQUEUE))
@@ -1876,12 +1943,15 @@ int tls_sw_recvmsg(struct sock *sk,
 		goto end;
 
 	/* Process pending decrypted records. It must be non-zero-copy */
-	err = process_rx_list(ctx, msg, &control, 0, len, is_peek, &rx_more);
+	err = process_rx_list(sk, ctx, msg, &control, 0, len, is_peek,
+			      &rx_more);
 	if (err < 0)
 		goto end;
 
 	/* process_rx_list() will set @control if it processed any records */
 	copied = err;
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
 	if (len <= copied || rx_more ||
 	    (control && control != TLS_RECORD_TYPE_DATA))
 		goto end;
@@ -1891,6 +1961,7 @@ int tls_sw_recvmsg(struct sock *sk,
 
 	zc_capable = !is_kvec && !is_peek && ctx->zc_capable;
 	decrypted = 0;
+recv_again:
 	while (len && (decrypted + copied < target || tls_strp_msg_ready(ctx))) {
 		struct tls_decrypt_arg darg;
 		int to_decrypt, chunk;
@@ -1904,6 +1975,32 @@ int tls_sw_recvmsg(struct sock *sk,
 
 		rxm = strp_msg(tls_strp_msg(ctx));
 		tlm = tls_msg(tls_strp_msg(ctx));
+		if (is_peek && ctx->rx_list_forced) {
+			struct sk_buff *head = skb_peek(&ctx->rx_list);
+			struct sk_buff *tail = skb_peek_tail(&ctx->rx_list);
+			unsigned int reserve, rmem;
+
+			if (head && !head->sk) {
+				tls_rx_list_charge(sk, ctx, head, true);
+				if (!head->sk)
+					goto recv_end;
+			}
+			if (tail && !tail->sk) {
+				tls_rx_list_charge(sk, ctx, tail, true);
+				if (!tail->sk)
+					goto recv_end;
+			}
+
+			reserve = max_t(unsigned int, tls_strp_msg(ctx)->truesize,
+					SKB_TRUESIZE(0) + PAGE_SIZE +
+					PAGE_ALIGN(rxm->full_len));
+			rmem = atomic_read(&sk->sk_rmem_alloc);
+
+			if (rmem >= (unsigned int)READ_ONCE(sk->sk_rcvbuf) ||
+			    reserve > INT_MAX || rmem > INT_MAX - reserve ||
+			    !__sk_rmem_schedule(sk, reserve, false))
+				goto recv_end;
+		}
 
 		to_decrypt = rxm->full_len - prot->overhead_size;
 
@@ -1937,7 +2034,7 @@ int tls_sw_recvmsg(struct sock *sk,
 			DEBUG_NET_WARN_ON_ONCE(darg.zc);
 			tls_rx_rec_done(ctx);
 put_on_rx_list_err:
-			__skb_queue_tail(&ctx->rx_list, darg.skb);
+			tls_rx_list_add(sk, ctx, darg.skb, false, true);
 			goto recv_end;
 		}
 
@@ -1967,7 +2064,16 @@ int tls_sw_recvmsg(struct sock *sk,
 put_on_rx_list:
 				decrypted += chunk;
 				len -= chunk;
-				__skb_queue_tail(&ctx->rx_list, skb);
+				if (tls_rx_list_add(sk, ctx, skb, false,
+						    !async || is_peek)) {
+					async_retry = async && !is_peek;
+					goto recv_end;
+				}
+				if (atomic_read(&sk->sk_rmem_alloc) >=
+				    READ_ONCE(sk->sk_rcvbuf)) {
+					async_retry = async && !is_peek;
+					goto recv_end;
+				}
 				if (unlikely(control != TLS_RECORD_TYPE_DATA))
 					break;
 				continue;
@@ -2021,19 +2127,34 @@ int tls_sw_recvmsg(struct sock *sk,
 
 		/* Drain records from the rx_list & copy if required */
 		if (is_peek)
-			err = process_rx_list(ctx, msg, &control, copied + peeked,
+			err = process_rx_list(sk, ctx, msg, &control,
+					      copied + peeked,
 					      decrypted - peeked, is_peek, NULL);
 		else
-			err = process_rx_list(ctx, msg, &control, 0,
+			err = process_rx_list(sk, ctx, msg, &control, 0,
 					      async_copy_bytes, is_peek, NULL);
 
 		/* we could have copied less than we wanted, and possibly nothing */
 		decrypted += max(err, 0) - async_copy_bytes;
+		if (async_retry && err >= 0 && len &&
+		    decrypted + copied < target &&
+		    skb_queue_empty(&ctx->rx_list)) {
+			copied += decrypted;
+			decrypted = 0;
+			async_retry = false;
+			async = false;
+			async_copy_bytes = 0;
+			goto recv_again;
+		}
 	}
 
 	copied += decrypted;
 
 end:
+	sk_mem_reclaim(sk);
+	tls_rx_list_charge_tail(sk, ctx);
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
 	tls_rx_reader_unlock(sk, ctx);
 	return copied ? : err;
 }
@@ -2098,7 +2219,7 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 		if (rxm->full_len)
 			break;
 
-		consume_skb(skb);
+		tls_rx_list_free(sk, ctx, skb);
 	}
 
 	chunk = min_t(unsigned int, rxm->full_len, len);
@@ -2112,14 +2233,14 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 		goto splice_requeue;
 	}
 
-	consume_skb(skb);
+	tls_rx_list_free(sk, ctx, skb);
 
 splice_read_end:
 	tls_rx_reader_unlock(sk, ctx);
 	return copied ? : err;
 
 splice_requeue:
-	__skb_queue_head(&ctx->rx_list, skb);
+	tls_rx_list_add(sk, ctx, skb, true, true);
 	goto splice_read_end;
 }
 
@@ -2196,7 +2317,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 		 * here instead.
 		 */
 		if (rxm->full_len == 0) {
-			consume_skb(skb);
+			tls_rx_list_free(sk, ctx, skb);
 			continue;
 		}
 
@@ -2210,9 +2331,9 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 		if (used < rxm->full_len) {
 			rxm->offset += used;
 			rxm->full_len -= used;
-			__skb_queue_head(&ctx->rx_list, skb);
+			tls_rx_list_add(sk, ctx, skb, true, true);
 		} else {
-			consume_skb(skb);
+			tls_rx_list_free(sk, ctx, skb);
 		}
 	}
 
@@ -2221,7 +2342,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	return copied ? : err;
 
 read_sock_requeue:
-	__skb_queue_head(&ctx->rx_list, skb);
+	tls_rx_list_add(sk, ctx, skb, true, true);
 	goto read_sock_end;
 }
 
diff --git a/tools/testing/selftests/net/tls.c b/tools/testing/selftests/net/tls.c
index 59e403b5f1..6891514188 100644
--- a/tools/testing/selftests/net/tls.c
+++ b/tools/testing/selftests/net/tls.c
@@ -14,6 +14,7 @@
 #include <linux/tls.h>
 #include <linux/tcp.h>
 #include <linux/socket.h>
+#include <linux/sock_diag.h>
 
 #include <sys/epoll.h>
 #include <sys/types.h>
@@ -109,6 +110,15 @@ static void memrnd(void *s, size_t n)
 		*byte++ = rand();
 }
 
+static __u32 get_rmem(struct __test_metadata *_metadata, int fd)
+{
+	__u32 meminfo[SK_MEMINFO_VARS] = {};
+	socklen_t len = sizeof(meminfo);
+
+	EXPECT_EQ(getsockopt(fd, SOL_SOCKET, SO_MEMINFO, meminfo, &len), 0);
+	return meminfo[SK_MEMINFO_RMEM_ALLOC];
+}
+
 static void ulp_sock_pair(struct __test_metadata *_metadata,
 			  int *fd, int *cfd, bool *notls)
 {
@@ -889,6 +899,96 @@ TEST_F(tls, splice_to_pipe)
 	EXPECT_EQ(memcmp(mem_send, mem_recv, send_len), 0);
 }
 
+TEST_F(tls, splice_requeue_rmem)
+{
+	__u32 rmem_before, rmem_first, rmem_second;
+	int send_len = TLS_PAYLOAD_MAX_LEN;
+	char mem_send[TLS_PAYLOAD_MAX_LEN];
+	char mem_recv[TLS_PAYLOAD_MAX_LEN];
+	int p[2];
+
+	if (self->notls)
+		SKIP(return, "no TLS support");
+
+	memrnd(mem_send, sizeof(mem_send));
+	ASSERT_GE(pipe(p), 0);
+	rmem_before = get_rmem(_metadata, self->cfd);
+
+	ASSERT_EQ(send(self->fd, mem_send, send_len, 0), send_len);
+	ASSERT_EQ(splice(self->cfd, NULL, p[1], NULL, 1, 0), 1);
+	ASSERT_EQ(read(p[0], mem_recv, 1), 1);
+	rmem_first = get_rmem(_metadata, self->cfd);
+	EXPECT_GE(rmem_first, rmem_before + send_len);
+
+	ASSERT_EQ(splice(self->cfd, NULL, p[1], NULL, 1, 0), 1);
+	ASSERT_EQ(read(p[0], mem_recv + 1, 1), 1);
+	rmem_second = get_rmem(_metadata, self->cfd);
+	TH_LOG("rmem before=%u first=%u second=%u",
+	       rmem_before, rmem_first, rmem_second);
+	EXPECT_EQ(rmem_second, rmem_first);
+
+	ASSERT_EQ(recv(self->cfd, mem_recv + 2, send_len - 2, MSG_WAITALL),
+		  send_len - 2);
+	EXPECT_EQ(memcmp(mem_send, mem_recv, send_len), 0);
+	EXPECT_EQ(get_rmem(_metadata, self->cfd), rmem_before);
+
+	close(p[0]);
+	close(p[1]);
+}
+
+TEST_F(tls, peek_window_update)
+{
+	char send_buf[TLS_PAYLOAD_MAX_LEN] = {};
+	char peek_buf[512 * 1024];
+	struct tcp_info info = {};
+	struct timeval tv = { .tv_usec = 250000 };
+	__u32 rmem_before, rmem_after;
+	socklen_t info_len;
+	ssize_t peeked = 0;
+	int rcvbuf = 147456;
+	int i;
+
+	if (self->notls)
+		SKIP(return, "no TLS support");
+
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, sizeof(rcvbuf)), 0);
+	for (i = 0; i < 32; i++)
+		ASSERT_EQ(send(self->fd, send_buf, sizeof(send_buf), 0),
+			  sizeof(send_buf));
+
+	for (i = 0; i < 5000; i++) {
+		peeked = recv(self->cfd, peek_buf, sizeof(peek_buf) - 1,
+			      MSG_PEEK | MSG_DONTWAIT);
+		info_len = sizeof(info);
+		ASSERT_EQ(getsockopt(self->fd, IPPROTO_TCP, TCP_INFO,
+				     &info, &info_len), 0);
+		if (!info.tcpi_snd_wnd && info.tcpi_backoff >= 2)
+			break;
+		usleep(1000);
+	}
+	ASSERT_LT(i, 5000);
+	ASSERT_GT(peeked, 0);
+	rmem_before = get_rmem(_metadata, self->cfd);
+	ASSERT_GE(rmem_before, sizeof(send_buf));
+	ASSERT_GT(info.tcpi_notsent_bytes, 0);
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVTIMEO,
+			     &tv, sizeof(tv)), 0);
+	ASSERT_EQ(recv(self->cfd, peek_buf, peeked, MSG_WAITALL), peeked);
+	rmem_after = get_rmem(_metadata, self->cfd);
+	for (i = 0; i < 250; i++) {
+		info_len = sizeof(info);
+		ASSERT_EQ(getsockopt(self->fd, IPPROTO_TCP, TCP_INFO,
+				     &info, &info_len), 0);
+		if (info.tcpi_snd_wnd)
+			break;
+		usleep(1000);
+	}
+	TH_LOG("peeked=%zd rmem before=%u after=%u sender window=%u wait=%d ms",
+	       peeked, rmem_before, rmem_after, info.tcpi_snd_wnd, i);
+	EXPECT_LT(i, 250);
+}
+
 /* The socket's O_NONBLOCK governs the record wait, as on a plain TCP
  * socket, even without SPLICE_F_NONBLOCK.
  */
-- 
2.43.0

