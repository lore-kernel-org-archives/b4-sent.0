MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-tls-peek-rmem-v6-1-7fa5151a02c1@certik.com>
X-B4-Tracking: v=1; b=H4sIAOeoIGsC/yWMQQ7CIBBFr9LM2kkKVRZexbgYYGrRFhqGGpOmd
 xd0+V7+fzsI58AC126HzO8gIcUK5tSBmyg+GIOvDLrXRml1wTILrswvzAsvOFryNNC5V2aA+lk
 zj+Hz690gcoH7X8pmn+xKK7WZJWG0maKbmhKOvqQ0Y/NwHF8jy+m9lgAAAA==
X-Change-ID: 20261215-tls-peek-rmem-fbada3a40163
From: Dickson Wu <dickson.wu@certik.com>
Date: Tue, 15 Dec 2026 02:41:18 +0000
Subject: [PATCH net v6] tls: charge decrypted records held on rx_list to
 the socket
To: netdev@vger.kernel.org
Cc: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Sabrina Dubroca <sd@queasysnail.net>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Neal Cardwell <ncardwell@google.com>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Vakul Garg <vakul.garg@nxp.com>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 Matthieu Baerts <matttbe@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797302503; l=30013;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=TqpAAevjMNDfekIeu94Q7H78SYoK1L08Obinr4oo6bQ=;
 b=7m9m0HcxFPhON/z52NKwJThRsoLu6VL65eSWeE9RJQ+wSOClBczs3nS2rkJwPfNKRHg42MZdF
 F//rn3LTOjTAUEYx/Q0FiFMYaFGF0gDeZXKPLkZhsWyb/XlOIK5HU29
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSG_PEEK can leave decrypted records on rx_list after TLS has consumed
their encrypted TCP skbs. The cleartext skbs have no socket owner, so the
memory they hold is not charged to the socket, the TCP memory counters or
the reader's memcg. A single peek with a large length keeps decrypting and
pinning records while TCP reopens the window for more, which can drive a
global OOM that kills processes in other cgroups.

Charge a newly decrypted skb to the socket when it is retained on rx_list.
Reject a normal receive reservation if the retained rx_list truesize would
cross sk_rcvbuf, even if sk_rmem_schedule() could charge more. Force one
charge for the already decrypted record on failure, then stop decrypting.
No normal retained-list charge crosses sk_rcvbuf; sk_rmem_alloc can be
higher while TCP ciphertext is also queued. After a forced charge, peeks
test the remaining retained-list budget and a one-record receive
reservation, allowing a peek-only reader to consume queued ciphertext while
the list has room. A blocking MSG_PEEK or MSG_PEEK | MSG_WAITALL can return
short at the list bound while ciphertext remains queued. Consuming rx_list
clears the forced marker.

If forcing that record would take the signed sk_rmem_alloc counter past
INT_MAX, leave it as the one unowned retained exception. Retry charging an
unowned list head or tail before any further marked peek and stop while it
cannot be charged. The marked-peek probe also checks INT_MAX, so the socket
counter never wraps from this charge path. This probe is not a guarantee:
consuming TCP ciphertext can reclaim its forward allocation before the
cleartext charge, which may still need the one forced charge.

Synchronous readers that consume full records do not retain the cleartext
skb. With async crypto, normally reserved records can be queued briefly
before the same call drains them. Stop and drain when retained rx_list
truesize reaches sk_rcvbuf, or return a short blocking read before sleeping
if retained data remains and TCP's current or newly selected receive window
is zero. The latter uses TCP's free-space and receive-MSS thresholds, which
can close the window before sk_rmem_alloc reaches sk_rcvbuf. If a non-peek
async record cannot be reserved, drain it without forcing and resume the
read; charge it only if an error leaves it on rx_list. Account bytes copied
before that retry so a later async error cannot hide them from the caller.
Reclaim any speculative receive reservation still present on exit; TCP
ciphertext consumption usually reclaims it earlier.

A failed transient reservation stops decryption immediately, so only the
newest list tail can be unowned at reader exit. Charge at most that one
tail if an async error leaves it retained.

Clear the forced marker when splice or read_sock frees the last list
record, so a later partially retained record starts with fresh state.

tls_sw_splice_read() and tls_sw_read_sock() can also put a newly decrypted
record back at the head of rx_list after a partial read, so charge those
insertions too. An skb that was charged when it was first retained keeps
that charge when it is dequeued and requeued, and is not charged again.

Send a TCP window update when charged rx_list memory is released. Without
this, a reader can drain a peeked list and wait for a zero-window probe
before the sender resumes. Export __tcp_cleanup_rbuf() for modular TLS so
it can send this ACK without receive-queue dequeue bookkeeping.

Export sk_forced_mem_schedule() so TLS built as a module can use it, and
add splice, window-update and blocking-peek selftests for retained records.
The window test drains only retained list bytes with a bounded read, then
checks for a window update or newly ACKed data before decrypting another
record.

Fixes: 692d7b5d1f91 ("tls: Fix recvmsg() to be able to peek across multiple records")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v6:
- Address Sashiko's five findings on v4.
- selftests: raise the requested SO_RCVBUF to 262144, size the seed
  from the effective buffer and bound nonblocking setup sends.
- selftests: wait for a fresh zero-window probe reply after backoff
  two, then poll up to 500 ms for an open window or new ACKed data.
  This avoids the debug-kernel timing failure reported by Matthieu Baerts.
- v5: https://lore.kernel.org/r/20261211-tls-rxlist-rmem-v5-1-eae844a31dff@certik.com

Changes in v5:
- Wrap two lines to 80 columns. No functional change.
- v4: https://lore.kernel.org/r/20261210-tls-rxlist-rmem-v4-1-444a3b8aec19@certik.com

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

Tested: net/main 548a0565220f, x86_64 UML with KASAN and debug.
- CONFIG_TLS=y and =m built with W=1, PROVE_LOCKING, LOCKDEP,
  DEBUG_ATOMIC_SLEEP, DEBUG_NET, DEBUG_VM and DEBUG_OBJECTS. The modular
  kernel loaded tls.ko and passed both focused tests.
- The full TLS selftest suite passed 992/992 with no skips. An explicit
  kmemleak scan found only the two known UML make_uml_dir() allocations
  also present on unpatched net/main.
- peek_window_update passed 50/50 normal and 50/50 CPU-contended pinned
  runs, plus 1/1 with guest rmem_max=131072.
- The blocking-peek regression passed in the full suite and after the
  no-ACK control; with the unchanged v5 kernel code it timed out and
  failed.
- With only TLS cleanup ACK calls removed, peek_window_update failed
  0/1 with a zero sender window through the 500 ms post-drain poll.
  Restoring the committed kernel made it pass 1/1.
Not covered: TLS device offload, the async non-peek path, the in-kernel
read_sock caller, a dedicated tcp_mem[2] limit run and the 2 GiB signed
counter edge were not exercised in this UML run. The exact netdev CI
debug configuration was unavailable; the tested options are listed above.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.


 include/net/tls.h                 |   2 +
 net/ipv4/tcp.c                    |   2 +
 net/tls/tls_sw.c                  | 204 ++++++++++++++++++++--
 tools/testing/selftests/net/tls.c | 280 ++++++++++++++++++++++++++++++
 4 files changed, 473 insertions(+), 15 deletions(-)

diff --git a/include/net/tls.h b/include/net/tls.h
index 0b001b8ab1..0a7d303fb1 100644
--- a/include/net/tls.h
+++ b/include/net/tls.h
@@ -132,12 +132,14 @@ struct tls_sw_context_rx {
 	struct crypto_aead *aead_recv;
 	struct crypto_wait async_wait;
 	struct sk_buff_head rx_list;	/* list of decrypted 'data' records */
+	u32 rx_list_rmem;
 	void (*saved_data_ready)(struct sock *sk);
 
 	u8 reader_present;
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
index 5f02d03a2d..daa4f9c9c8 100644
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
@@ -1737,6 +1738,9 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 
 		if (!is_peek) {
 			__skb_unlink(skb, &ctx->rx_list);
+			if (skb->sk)
+				ctx->rx_list_rmem -= skb->truesize;
+			freed |= !!skb->sk;
 			consume_skb(skb);
 		}
 
@@ -1745,6 +1749,8 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	err = 0;
 
 out:
+	if (freed)
+		__tcp_cleanup_rbuf(sk, 1);
 	return copied ? : err;
 more:
 	if (more)
@@ -1840,6 +1846,107 @@ static void tls_rx_reader_unlock(struct sock *sk, struct tls_sw_context_rx *ctx)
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
+	failed = overflow || ctx->rx_list_rmem >= rcvbuf ||
+		 size > rcvbuf - ctx->rx_list_rmem ||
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
+	if (skb->sk)
+		ctx->rx_list_rmem += skb->truesize;
+
+	return failed;
+}
+
+static bool tls_rx_list_charge_queued(struct sock *sk,
+				      struct tls_sw_context_rx *ctx,
+				      struct sk_buff *skb)
+{
+	bool failed = tls_rx_list_charge(sk, ctx, skb, true);
+
+	if (skb->sk)
+		ctx->rx_list_rmem += skb->truesize;
+	return failed;
+}
+
+static struct sk_buff *tls_rx_list_dequeue(struct tls_sw_context_rx *ctx)
+{
+	struct sk_buff *skb = __skb_dequeue(&ctx->rx_list);
+
+	if (skb && skb->sk)
+		ctx->rx_list_rmem -= skb->truesize;
+	return skb;
+}
+
+static void tls_rx_list_charge_tail(struct sock *sk,
+				    struct tls_sw_context_rx *ctx)
+{
+	struct sk_buff *skb = skb_peek_tail(&ctx->rx_list);
+
+	if (skb && !skb->sk)
+		tls_rx_list_charge_queued(sk, ctx, skb);
+}
+
+static bool tls_rx_window_stalled(struct sock *sk,
+				  struct tls_sw_context_rx *ctx)
+{
+	int allowed_space = tcp_full_space(sk);
+	int full_space = min_t(int, tcp_sk(sk)->window_clamp,
+			       allowed_space);
+	int free_space = tcp_space(sk);
+	int mss = min(inet_csk(sk)->icsk_ack.rcv_mss, full_space);
+
+	return !skb_queue_empty(&ctx->rx_list) &&
+	       (!tcp_receive_window(tcp_sk(sk)) || full_space <= 0 ||
+		(free_space < (full_space >> 1) &&
+		 (free_space < (allowed_space >> 4) || free_space < mss)));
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
@@ -1861,6 +1968,7 @@ int tls_sw_recvmsg(struct sock *sk,
 	bool is_peek = flags & MSG_PEEK;
 	bool rx_more = false;
 	bool released = true;
+	bool async_retry = false;
 	bool zc_capable;
 
 	if (unlikely(flags & MSG_ERRQUEUE))
@@ -1876,12 +1984,15 @@ int tls_sw_recvmsg(struct sock *sk,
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
@@ -1891,10 +2002,17 @@ int tls_sw_recvmsg(struct sock *sk,
 
 	zc_capable = !is_kvec && !is_peek && ctx->zc_capable;
 	decrypted = 0;
+recv_again:
 	while (len && (decrypted + copied < target || tls_strp_msg_ready(ctx))) {
 		struct tls_decrypt_arg darg;
 		int to_decrypt, chunk;
 
+		if (decrypted + copied && !tls_strp_msg_ready(ctx) &&
+		    tls_rx_window_stalled(sk, ctx)) {
+			async_retry = async && !is_peek;
+			goto recv_end;
+		}
+
 		err = tls_rx_rec_wait(sk, flags & MSG_DONTWAIT,
 				      released, !!(decrypted + copied));
 		if (err <= 0)
@@ -1904,6 +2022,36 @@ int tls_sw_recvmsg(struct sock *sk,
 
 		rxm = strp_msg(tls_strp_msg(ctx));
 		tlm = tls_msg(tls_strp_msg(ctx));
+		if (is_peek && ctx->rx_list_forced) {
+			struct sk_buff *head = skb_peek(&ctx->rx_list);
+			struct sk_buff *tail = skb_peek_tail(&ctx->rx_list);
+			unsigned int reserve, rmem, rcvbuf;
+
+			if (head && !head->sk) {
+				tls_rx_list_charge_queued(sk, ctx, head);
+				if (!head->sk)
+					goto recv_end;
+			}
+			if (tail && !tail->sk) {
+				tls_rx_list_charge_queued(sk, ctx, tail);
+				if (!tail->sk)
+					goto recv_end;
+			}
+
+			reserve = SKB_TRUESIZE(0) + PAGE_SIZE +
+				  PAGE_ALIGN(rxm->full_len);
+			if (ctx->strp.copy_mode)
+				reserve = max(reserve,
+					      tls_strp_msg(ctx)->truesize);
+			rmem = atomic_read(&sk->sk_rmem_alloc);
+			rcvbuf = READ_ONCE(sk->sk_rcvbuf);
+
+			if (ctx->rx_list_rmem >= rcvbuf ||
+			    reserve > rcvbuf - ctx->rx_list_rmem ||
+			    reserve > INT_MAX || rmem > INT_MAX - reserve ||
+			    !__sk_rmem_schedule(sk, reserve, false))
+				goto recv_end;
+		}
 
 		to_decrypt = rxm->full_len - prot->overhead_size;
 
@@ -1937,7 +2085,7 @@ int tls_sw_recvmsg(struct sock *sk,
 			DEBUG_NET_WARN_ON_ONCE(darg.zc);
 			tls_rx_rec_done(ctx);
 put_on_rx_list_err:
-			__skb_queue_tail(&ctx->rx_list, darg.skb);
+			tls_rx_list_add(sk, ctx, darg.skb, false, true);
 			goto recv_end;
 		}
 
@@ -1967,7 +2115,18 @@ int tls_sw_recvmsg(struct sock *sk,
 put_on_rx_list:
 				decrypted += chunk;
 				len -= chunk;
-				__skb_queue_tail(&ctx->rx_list, skb);
+				if (tls_rx_list_add(sk, ctx, skb, false,
+						    !async || is_peek)) {
+					async_retry = async && !is_peek;
+					goto recv_end;
+				}
+				if (ctx->rx_list_rmem >=
+				    READ_ONCE(sk->sk_rcvbuf) ||
+				    (!tls_strp_msg_ready(ctx) &&
+				     tls_rx_window_stalled(sk, ctx))) {
+					async_retry = async && !is_peek;
+					goto recv_end;
+				}
 				if (unlikely(control != TLS_RECORD_TYPE_DATA))
 					break;
 				continue;
@@ -2021,19 +2180,34 @@ int tls_sw_recvmsg(struct sock *sk,
 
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
@@ -2067,7 +2241,7 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 
 	for (;;) {
 		if (!skb_queue_empty(&ctx->rx_list)) {
-			skb = __skb_dequeue(&ctx->rx_list);
+			skb = tls_rx_list_dequeue(ctx);
 		} else {
 			struct tls_decrypt_arg darg;
 
@@ -2098,7 +2272,7 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 		if (rxm->full_len)
 			break;
 
-		consume_skb(skb);
+		tls_rx_list_free(sk, ctx, skb);
 	}
 
 	chunk = min_t(unsigned int, rxm->full_len, len);
@@ -2112,14 +2286,14 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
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
 
@@ -2156,7 +2330,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	decrypted = 0;
 	while (desc->count) {
 		if (!skb_queue_empty(&ctx->rx_list)) {
-			skb = __skb_dequeue(&ctx->rx_list);
+			skb = tls_rx_list_dequeue(ctx);
 			rxm = strp_msg(skb);
 			tlm = tls_msg(skb);
 		} else {
@@ -2196,7 +2370,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 		 * here instead.
 		 */
 		if (rxm->full_len == 0) {
-			consume_skb(skb);
+			tls_rx_list_free(sk, ctx, skb);
 			continue;
 		}
 
@@ -2210,9 +2384,9 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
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
 
@@ -2221,7 +2395,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	return copied ? : err;
 
 read_sock_requeue:
-	__skb_queue_head(&ctx->rx_list, skb);
+	tls_rx_list_add(sk, ctx, skb, true, true);
 	goto read_sock_end;
 }
 
diff --git a/tools/testing/selftests/net/tls.c b/tools/testing/selftests/net/tls.c
index 59e403b5f1..aea50c5f13 100644
--- a/tools/testing/selftests/net/tls.c
+++ b/tools/testing/selftests/net/tls.c
@@ -9,17 +9,20 @@
 #include <poll.h>
 #include <stdio.h>
 #include <stdlib.h>
+#include <time.h>
 #include <unistd.h>
 
 #include <linux/tls.h>
 #include <linux/tcp.h>
 #include <linux/socket.h>
+#include <linux/sock_diag.h>
 
 #include <sys/epoll.h>
 #include <sys/types.h>
 #include <sys/sendfile.h>
 #include <sys/socket.h>
 #include <sys/stat.h>
+#include <sys/wait.h>
 
 #include "kselftest_harness.h"
 
@@ -109,6 +112,24 @@ static void memrnd(void *s, size_t n)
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
+static long long monotonic_ms(void)
+{
+	struct timespec ts;
+
+	if (clock_gettime(CLOCK_MONOTONIC, &ts))
+		return -1;
+	return (long long)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
+}
+
 static void ulp_sock_pair(struct __test_metadata *_metadata,
 			  int *fd, int *cfd, bool *notls)
 {
@@ -889,6 +910,265 @@ TEST_F(tls, splice_to_pipe)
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
+	struct timeval tv = { .tv_sec = 2 };
+	__u32 rmem_before, rmem_after;
+	__u64 acked_before, acked_limit;
+	socklen_t info_len, rcvbuf_len;
+	ssize_t peeked = -1, sent;
+	long long started, setup_deadline, post_started, post_deadline;
+	int rcvbuf = 262144, seed_records, i, ready = 0, success = 0;
+
+	if (self->notls)
+		SKIP(return, "no TLS support");
+
+	started = monotonic_ms();
+	ASSERT_GE(started, 0);
+	setup_deadline = started + 15000;
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, sizeof(rcvbuf)), 0);
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVTIMEO,
+			     &tv, sizeof(tv)), 0);
+	rcvbuf_len = sizeof(rcvbuf);
+	ASSERT_EQ(getsockopt(self->cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, &rcvbuf_len), 0);
+	seed_records = rcvbuf / (4 * sizeof(send_buf));
+	if (!seed_records)
+		SKIP(return, "receive buffer too small for window test");
+	if (seed_records > 8)
+		seed_records = 8;
+	for (i = 0; i < seed_records; i++) {
+		size_t offset = 0;
+
+		while (offset < sizeof(send_buf)) {
+			sent = send(self->fd, send_buf + offset,
+				    sizeof(send_buf) - offset, MSG_DONTWAIT);
+			if (sent > 0) {
+				offset += sent;
+				continue;
+			}
+			ASSERT_EQ(sent, -1);
+			ASSERT_EQ(errno, EAGAIN);
+			ASSERT_LT(monotonic_ms(), setup_deadline);
+			usleep(1000);
+		}
+	}
+	ASSERT_EQ(recv(self->cfd, peek_buf,
+		       seed_records * sizeof(send_buf), MSG_PEEK | MSG_WAITALL),
+		  (ssize_t)(seed_records * sizeof(send_buf)));
+	for (; i < 32; i++) {
+		sent = send(self->fd, send_buf, sizeof(send_buf),
+			    MSG_DONTWAIT);
+		if (sent < 0 && errno == EAGAIN)
+			break;
+		ASSERT_GT(sent, 0);
+	}
+	while (monotonic_ms() < setup_deadline) {
+		peeked = recv(self->cfd, peek_buf, sizeof(peek_buf) - 1,
+			      MSG_PEEK | MSG_DONTWAIT);
+		info_len = sizeof(info);
+		ASSERT_EQ(getsockopt(self->fd, IPPROTO_TCP, TCP_INFO,
+				     &info, &info_len), 0);
+		if (peeked > 0 && !info.tcpi_snd_wnd &&
+		    info.tcpi_backoff >= 2 && !info.tcpi_probes &&
+		    info.tcpi_last_ack_recv <= 100 &&
+		    info.tcpi_notsent_bytes) {
+			ready = 1;
+			break;
+		}
+		usleep(1000);
+	}
+	TH_LOG("seed=%zd wnd=%u bo=%u pr=%u age=%u ns=%u t=%lldms",
+	       peeked, info.tcpi_snd_wnd, info.tcpi_backoff,
+	       info.tcpi_probes, info.tcpi_last_ack_recv,
+	       info.tcpi_notsent_bytes, monotonic_ms() - started);
+	ASSERT_EQ(ready, 1);
+	ASSERT_GT(peeked, 0);
+	acked_before = info.tcpi_bytes_acked;
+	acked_limit = acked_before +
+		      (__u64)info.tcpi_unacked * info.tcpi_snd_mss;
+	rmem_before = get_rmem(_metadata, self->cfd);
+	ASSERT_GE(rmem_before, sizeof(send_buf));
+	ASSERT_EQ(recv(self->cfd, peek_buf, peeked, MSG_WAITALL), peeked);
+	rmem_after = get_rmem(_metadata, self->cfd);
+	post_started = monotonic_ms();
+	post_deadline = post_started + 500;
+	while (monotonic_ms() < post_deadline) {
+		info_len = sizeof(info);
+		ASSERT_EQ(getsockopt(self->fd, IPPROTO_TCP, TCP_INFO,
+				     &info, &info_len), 0);
+		if (monotonic_ms() >= post_deadline)
+			break;
+		if (info.tcpi_snd_wnd ||
+		    info.tcpi_bytes_acked > acked_limit) {
+			success = 1;
+			break;
+		}
+		usleep(1000);
+	}
+	TH_LOG("peek=%zd mem=%u/%u wnd=%u ack=%llu lim=%llu",
+	       peeked, rmem_before, rmem_after, info.tcpi_snd_wnd,
+	       (unsigned long long)(info.tcpi_bytes_acked - acked_before),
+	       (unsigned long long)(acked_limit - acked_before));
+	TH_LOG("wall=%lld ms post=%lld ms",
+	       monotonic_ms() - started, monotonic_ms() - post_started);
+	EXPECT_EQ(success, 1);
+}
+
+TEST(tls_peek_blocking_window)
+{
+	const char *path = "/proc/sys/net/ipv4/tcp_shrink_window";
+	const int records = 160;
+	const int total = records * TLS_PAYLOAD_MAX_LEN;
+	struct timeval tv = { .tv_sec = 2 };
+	struct tcp_info info = {};
+	char send_buf[TLS_PAYLOAD_MAX_LEN] = {};
+	char *peek_buf;
+	socklen_t len;
+	long long started, elapsed;
+	ssize_t peeked = -1;
+	FILE *file;
+	pid_t child;
+	struct tls_crypto_info_keys keys;
+	bool notls;
+	int fd, cfd;
+	int prior, written, close_err, rcvbuf = 1 << 20, status = 0;
+
+	tls_crypto_info_init(TLS_1_2_VERSION, TLS_CIPHER_AES_GCM_128,
+			     &keys, 0);
+	ulp_sock_pair(_metadata, &fd, &cfd, &notls);
+	if (notls)
+		SKIP(return, "no TLS support");
+	ASSERT_EQ(setsockopt(fd, SOL_TLS, TLS_TX, &keys, keys.len), 0);
+	ASSERT_EQ(setsockopt(cfd, SOL_TLS, TLS_RX, &keys, keys.len), 0);
+
+	peek_buf = malloc(total);
+	ASSERT_NE(peek_buf, NULL);
+	ASSERT_EQ(setsockopt(cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, sizeof(rcvbuf)), 0);
+	ASSERT_EQ(setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO,
+			     &tv, sizeof(tv)), 0);
+	len = sizeof(rcvbuf);
+	ASSERT_EQ(getsockopt(cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, &len), 0);
+	if (rcvbuf < 2 << 20) {
+		free(peek_buf);
+		SKIP(return, "receive buffer limit below 2 MiB");
+	}
+	file = fopen(path, "r");
+	if (!file) {
+		free(peek_buf);
+		SKIP(return, "TCP window shrink sysctl unavailable");
+	}
+	if (fscanf(file, "%d", &prior) != 1) {
+		fclose(file);
+		free(peek_buf);
+		SKIP(return, "cannot read TCP window shrink sysctl");
+	}
+	fclose(file);
+	file = fopen(path, "w");
+	if (!file) {
+		free(peek_buf);
+		SKIP(return, "TCP window shrink sysctl is read only");
+	}
+	written = fprintf(file, "1\n");
+	close_err = fclose(file);
+	if (written != 2 || close_err) {
+		free(peek_buf);
+		SKIP(return, "cannot enable TCP window shrink");
+	}
+
+	child = fork();
+	EXPECT_GE(child, 0);
+	if (child < 0)
+		goto restore;
+	if (!child) {
+		int i;
+
+		close(cfd);
+		for (i = 0; i < records; i++) {
+			if (send(fd, send_buf, sizeof(send_buf),
+				 MSG_DONTWAIT) != sizeof(send_buf))
+				_exit(1);
+			usleep(1000);
+		}
+		_exit(0);
+	}
+	started = monotonic_ms();
+	peeked = recv(cfd, peek_buf, total, MSG_PEEK | MSG_WAITALL);
+	elapsed = monotonic_ms() - started;
+	EXPECT_EQ(waitpid(child, &status, 0), child);
+	EXPECT_TRUE(WIFEXITED(status));
+	if (WIFEXITED(status))
+		EXPECT_EQ(WEXITSTATUS(status), 0);
+	len = sizeof(info);
+	EXPECT_EQ(getsockopt(fd, IPPROTO_TCP, TCP_INFO,
+			     &info, &len), 0);
+	TH_LOG("peek=%zd elapsed=%lld rmem=%u rcvbuf=%d wnd=%u ns=%u",
+	       peeked, elapsed, get_rmem(_metadata, cfd), rcvbuf,
+	       info.tcpi_snd_wnd, info.tcpi_notsent_bytes);
+	EXPECT_GT(peeked, 0);
+	EXPECT_LT(peeked, total);
+	EXPECT_LT(elapsed, 1500);
+	EXPECT_LT(get_rmem(_metadata, cfd), (__u32)rcvbuf);
+	EXPECT_EQ(info.tcpi_snd_wnd, 0);
+	EXPECT_GE(info.tcpi_notsent_bytes, TLS_PAYLOAD_MAX_LEN);
+
+restore:
+	file = fopen(path, "w");
+	EXPECT_NE(file, NULL);
+	if (file) {
+		written = fprintf(file, "%d\n", prior);
+		close_err = fclose(file);
+		EXPECT_GT(written, 0);
+		EXPECT_EQ(close_err, 0);
+	}
+	free(peek_buf);
+	close(cfd);
+	close(fd);
+}
+
 /* The socket's O_NONBLOCK governs the record wait, as on a plain TCP
  * socket, even without SPLICE_F_NONBLOCK.
  */
-- 
2.43.0

