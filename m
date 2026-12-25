MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-tls-peek-rmem-v11-v11-1-f2f0400f0f54@certik.com>
X-B4-Tracking: v=1; b=H4sIAHnBLWsC/yXMQQrCMBQE0KuUv/aDibRQryIuknS00TYp+WkRS
 u9uost5zMxOguQhdG12Sti8+BhKUOrUkBtNeIL9UID0WXdK65bzJLwAb04zZt6UYtubFpceHTB
 Q2S0JD//5nd4oINP9j7LaF1yub7VmjYBtMsGNlQRhyDFOXJ2O4wv0VH/rmwAAAA==
X-Change-ID: 20261225-tls-peek-rmem-v11-b9a5e39e6eed
From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 25 Dec 2026 01:11:56 +0000
Subject: [PATCH net v11] tls: charge decrypted records held on rx_list to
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798160761; l=19685;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=aNxCIYx70yrePPrmQ1ZP43WwGWRDQr3wwjjEf8ZvS1E=;
 b=NBjNGBVJohf2Bj607N7niHT/aAkCxgZ2b1gZ0BciHZRlGsKnLLunlAK+nckmnNeld+/d8uGz2
 80t0VvQZLfRABA9sn19erzU9x+OeHaMilMv59FVpoxB3+4fr+myRir5
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSG_PEEK can retain decrypted records after TLS frees their ciphertext
skbs. The plaintext then escapes socket and memory cgroup accounting,
allowing repeated peeks to reopen TCP's window while memory grows.

Charge retained records, cap ordinary charges at sk_rcvbuf, and permit
one forced charge for an already decrypted record. Recheck an uncharged
record before another peek decryption. Release charges on consumption
and update TCP's receive window. Account for the base skb in copy mode.

A blocking MSG_PEEK can return a short prefix, and then the same one
again, when MSG_WAITALL or SO_RCVLOWAT asks for more than fits under
the limit, even without SO_RCVTIMEO. Consuming data or growing
SO_RCVBUF allows progress. Pending async ciphertext is outside the
limit, and an unlocked TCP charge can race the INT_MAX accounting
snapshot at a privileged near-INT_MAX buffer.

Outside net/tls, include/net/tls.h holds the RX list accounting state;
net/ipv4/tcp.c exports the two TCP helpers needed by CONFIG_TLS=m; and
tools/testing/selftests/net/tls.c tests retained receive charges and
release on consumption.

This bug was found and the fix prepared with AI coding tools (OpenAI
Codex agents, with review by Claude).

Fixes: 692d7b5d1f91 ("tls: Fix recvmsg() to be able to peek across multiple records")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v11:
- Keep bounded rx_list charges, one forced record, charge release, and
  TCP receive window cleanup.
- Drop the repeat-bound wait, SO_RCVBUF callback, TCP zero-window ULP
  hook, and parser pressure change.
- Keep the copy-mode skb base charge and two TCP exports for TLS=m.
- Replace the v10 timing selftests with short deterministic checks.
- v10: https://lore.kernel.org/r/20261221-tls-peek-rmem-v10-1-8536984c0308@certik.com

Tested:
- Base 4fce10a18a46651e1994b112e8fb44038d1c02b3, x86_64 KASAN
  QEMU: AES-GCM focused test failed at the charge check, 0/1.
- Patched x86_64 KASAN QEMU: focused selftests 13/13, ten runs beside
  a CPU hog 13/13 each, and full TLS suite 978/978.
- Patched x86_64 KASAN QEMU: out-of-patch behavior checks 3/3
  (blocking peek, signal and close, buffer growth, window update,
  charged splice requeue).
 include/net/tls.h                 |   2 +
 net/ipv4/tcp.c                    |   2 +
 net/tls/tls_strp.c                |   3 +-
 net/tls/tls_sw.c                  | 234 +++++++++++++++++++++++++++---
 tools/testing/selftests/net/tls.c |  44 ++++++
 5 files changed, 261 insertions(+), 24 deletions(-)

diff --git a/include/net/tls.h b/include/net/tls.h
index 660d86c9a287..311773ed36df 100644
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
index f98c106db550..118206c3b007 100644
--- a/net/ipv4/tcp.c
+++ b/net/ipv4/tcp.c
@@ -925,6 +925,7 @@ void sk_forced_mem_schedule(struct sock *sk, int size)
 
 	sk_memory_allocated_add(sk, amt);
 }
+EXPORT_SYMBOL_GPL(sk_forced_mem_schedule);
 
 struct sk_buff *tcp_stream_alloc_skb(struct sock *sk, gfp_t gfp,
 				     bool force_schedule)
@@ -1623,6 +1624,7 @@ void __tcp_cleanup_rbuf(struct sock *sk, int copied)
 		tcp_send_ack(sk);
 	}
 }
+EXPORT_SYMBOL_GPL(__tcp_cleanup_rbuf);
 
 void tcp_cleanup_rbuf(struct sock *sk, int copied)
 {
diff --git a/net/tls/tls_strp.c b/net/tls/tls_strp.c
index 53d3256d0114..4e4cacd6531f 100644
--- a/net/tls/tls_strp.c
+++ b/net/tls/tls_strp.c
@@ -423,7 +423,8 @@ static int tls_strp_read_copy(struct tls_strparser *strp, bool qshort)
 
 	strp->anchor->len = 0;
 	strp->anchor->data_len = 0;
-	strp->anchor->truesize = round_up(need_spc, PAGE_SIZE);
+	strp->anchor->truesize = SKB_TRUESIZE(0) +
+				 round_up(need_spc, PAGE_SIZE);
 
 	tls_strp_read_copyin(strp);
 
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index a1c31398d763..23f8fe53305d 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -1114,10 +1114,13 @@ void tls_sw_splice_eof(struct socket *sock)
  * consumed via sock_error().
  */
 static int
-tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied)
+tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied,
+		bool *retention_bound)
 {
-	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_get_ctx(sk));
+	struct tls_context *tls_ctx = tls_get_ctx(sk);
+	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_ctx);
 	DEFINE_WAIT_FUNC(wait, woken_wake_function);
+	u32 reserve, rcvbuf;
 	long timeo;
 	int ret;
 
@@ -1169,12 +1172,38 @@ tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied)
 		if (!timeo)
 			return -EAGAIN;
 
+		rcvbuf = READ_ONCE(sk->sk_rcvbuf);
+		reserve = SKB_TRUESIZE(0) + PAGE_SIZE +
+			  PAGE_ALIGN(ctx->strp.stm.full_len ?:
+				     TLS_MAX_PAYLOAD_SIZE +
+				     tls_ctx->prot_info.overhead_size);
+		if (retention_bound && has_copied && ctx->rx_list_rmem &&
+		    (!tcp_receive_window(tcp_sk(sk)) ||
+		     tcp_sk(sk)->rcv_wnd <
+		     (1U << tcp_sk(sk)->rx_opt.rcv_wscale))) {
+			__tcp_cleanup_rbuf(sk, 1);
+			if (!tcp_receive_window(tcp_sk(sk)) ||
+			    tcp_sk(sk)->rcv_wnd <
+			    (1U << tcp_sk(sk)->rx_opt.rcv_wscale)) {
+				*retention_bound = true;
+				return 0;
+			}
+		}
+		if (retention_bound && has_copied && ctx->rx_list_rmem &&
+		    (ctx->rx_list_rmem >= rcvbuf ||
+		     reserve > rcvbuf - ctx->rx_list_rmem ||
+		     (ctx->rx_list_rmem >= rcvbuf / 2 &&
+		      atomic_read(&sk->sk_rmem_alloc) >=
+		      rcvbuf - (rcvbuf >> 4)))) {
+			*retention_bound = true;
+			return 0;
+		}
+
 		ctx->empty_run = 0;
 		released = true;
 		add_wait_queue(sk_sleep(sk), &wait);
 		sk_set_bit(SOCKWQ_ASYNC_WAITDATA, sk);
-		ret = sk_wait_event(sk, &timeo,
-				    tls_strp_msg_ready(ctx), &wait);
+		ret = sk_wait_event(sk, &timeo, tls_strp_msg_ready(ctx), &wait);
 		sk_clear_bit(SOCKWQ_ASYNC_WAITDATA, sk);
 		remove_wait_queue(sk_sleep(sk), &wait);
 
@@ -1672,7 +1701,7 @@ static void tls_rx_rec_done(struct tls_sw_context_rx *ctx)
  * true. Further, the records are removed from the rx_list if it is not a peek
  * case and the record has been consumed completely.
  */
-static int process_rx_list(struct tls_sw_context_rx *ctx,
+static int process_rx_list(struct sock *sk, struct tls_sw_context_rx *ctx,
 			   struct msghdr *msg,
 			   u8 *control,
 			   size_t skip,
@@ -1683,6 +1712,7 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	struct sk_buff *skb = skb_peek(&ctx->rx_list);
 	struct tls_msg *tlm;
 	ssize_t copied = 0;
+	bool freed = false;
 	int err;
 
 	while (skip && skb) {
@@ -1741,6 +1771,9 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 
 		if (!is_peek) {
 			__skb_unlink(skb, &ctx->rx_list);
+			if (skb->sk)
+				ctx->rx_list_rmem -= skb->truesize;
+			freed |= !!skb->sk;
 			consume_skb(skb);
 		}
 
@@ -1749,6 +1782,8 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	err = 0;
 
 out:
+	if (freed)
+		__tcp_cleanup_rbuf(sk, 1);
 	return copied ? : err;
 more:
 	if (more)
@@ -1844,6 +1879,92 @@ static void tls_rx_reader_unlock(struct sock *sk, struct tls_sw_context_rx *ctx)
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
+		if (!retain)
+			return true;
+		if (ctx->rx_list_forced || overflow) {
+			ctx->rx_list_forced = 1;
+			return true;
+		}
+		ctx->rx_list_forced = 1;
+		sk_forced_mem_schedule(sk, size);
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
@@ -1865,6 +1986,7 @@ int tls_sw_recvmsg(struct sock *sk,
 	bool is_peek = flags & MSG_PEEK;
 	bool rx_more = false;
 	bool released = true;
+	bool async_retry = false;
 	bool zc_capable;
 
 	if (unlikely(flags & MSG_ERRQUEUE))
@@ -1880,12 +2002,15 @@ int tls_sw_recvmsg(struct sock *sk,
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
@@ -1895,19 +2020,55 @@ int tls_sw_recvmsg(struct sock *sk,
 
 	zc_capable = !is_kvec && !is_peek && ctx->zc_capable;
 	decrypted = 0;
+recv_again:
 	while (len && (decrypted + copied < target || tls_strp_msg_ready(ctx))) {
 		struct tls_decrypt_arg darg;
+		bool retention_bound = false;
 		int to_decrypt, chunk;
 
 		err = tls_rx_rec_wait(sk, flags & MSG_DONTWAIT,
-				      released, !!(decrypted + copied));
-		if (err <= 0)
+				      released, !!(decrypted + copied),
+				      &retention_bound);
+		if (err <= 0) {
+			async_retry = retention_bound && async && !is_peek;
 			goto recv_end;
+		}
 
 		memset(&darg.inargs, 0, sizeof(darg.inargs));
 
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
+			    !__sk_rmem_schedule(sk, reserve, false)) {
+				goto recv_end;
+			}
+		}
 
 		to_decrypt = rxm->full_len - prot->overhead_size;
 
@@ -1941,7 +2102,7 @@ int tls_sw_recvmsg(struct sock *sk,
 			DEBUG_NET_WARN_ON_ONCE(darg.zc);
 			tls_rx_rec_done(ctx);
 put_on_rx_list_err:
-			__skb_queue_tail(&ctx->rx_list, darg.skb);
+			tls_rx_list_add(sk, ctx, darg.skb, false, true);
 			goto recv_end;
 		}
 
@@ -1971,7 +2132,16 @@ int tls_sw_recvmsg(struct sock *sk,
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
+				    READ_ONCE(sk->sk_rcvbuf)) {
+					async_retry = async && !is_peek;
+					goto recv_end;
+				}
 				if (unlikely(control != TLS_RECORD_TYPE_DATA))
 					break;
 				continue;
@@ -2025,19 +2195,34 @@ int tls_sw_recvmsg(struct sock *sk,
 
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
@@ -2071,11 +2256,11 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 
 	for (;;) {
 		if (!skb_queue_empty(&ctx->rx_list)) {
-			skb = __skb_dequeue(&ctx->rx_list);
+			skb = tls_rx_list_dequeue(ctx);
 		} else {
 			struct tls_decrypt_arg darg;
 
-			err = tls_rx_rec_wait(sk, nonblock, true, false);
+			err = tls_rx_rec_wait(sk, nonblock, true, false, NULL);
 			if (err <= 0)
 				goto splice_read_end;
 
@@ -2102,7 +2287,7 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 		if (rxm->full_len)
 			break;
 
-		consume_skb(skb);
+		tls_rx_list_free(sk, ctx, skb);
 	}
 
 	chunk = min_t(unsigned int, rxm->full_len, len);
@@ -2116,14 +2301,14 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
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
 
@@ -2160,13 +2345,14 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	decrypted = 0;
 	while (desc->count) {
 		if (!skb_queue_empty(&ctx->rx_list)) {
-			skb = __skb_dequeue(&ctx->rx_list);
+			skb = tls_rx_list_dequeue(ctx);
 			rxm = strp_msg(skb);
 			tlm = tls_msg(skb);
 		} else {
 			struct tls_decrypt_arg darg;
 
-			err = tls_rx_rec_wait(sk, true, released, !!copied);
+			err = tls_rx_rec_wait(sk, true, released, !!copied,
+					      NULL);
 			if (err <= 0)
 				goto read_sock_end;
 
@@ -2200,7 +2386,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 		 * here instead.
 		 */
 		if (rxm->full_len == 0) {
-			consume_skb(skb);
+			tls_rx_list_free(sk, ctx, skb);
 			continue;
 		}
 
@@ -2214,9 +2400,9 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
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
 
@@ -2225,7 +2411,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	return copied ? : err;
 
 read_sock_requeue:
-	__skb_queue_head(&ctx->rx_list, skb);
+	tls_rx_list_add(sk, ctx, skb, true, true);
 	goto read_sock_end;
 }
 
@@ -2384,6 +2570,8 @@ void tls_sw_release_resources_rx(struct sock *sk)
 
 	if (ctx->aead_recv) {
 		__skb_queue_purge(&ctx->rx_list);
+		ctx->rx_list_rmem = 0;
+		ctx->rx_list_forced = 0;
 		crypto_free_aead(ctx->aead_recv);
 		tls_strp_stop(&ctx->strp);
 		/* If tls_sw_strparser_arm() was not called (cleanup paths)
diff --git a/tools/testing/selftests/net/tls.c b/tools/testing/selftests/net/tls.c
index 59e403b5f12c..fd85d13d8b8e 100644
--- a/tools/testing/selftests/net/tls.c
+++ b/tools/testing/selftests/net/tls.c
@@ -14,12 +14,14 @@
 #include <linux/tls.h>
 #include <linux/tcp.h>
 #include <linux/socket.h>
+#include <linux/sock_diag.h>
 
 #include <sys/epoll.h>
 #include <sys/types.h>
 #include <sys/sendfile.h>
 #include <sys/socket.h>
 #include <sys/stat.h>
+#include <sys/time.h>
 
 #include "kselftest_harness.h"
 
@@ -109,6 +111,15 @@ static void memrnd(void *s, size_t n)
 		*byte++ = rand();
 }
 
+static __u32 tls_rmem(struct __test_metadata *_metadata, int fd)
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
@@ -889,6 +900,39 @@ TEST_F(tls, splice_to_pipe)
 	EXPECT_EQ(memcmp(mem_send, mem_recv, send_len), 0);
 }
 
+TEST_F(tls, peek_rmem)
+{
+	char buf[TLS_PAYLOAD_MAX_LEN] = {};
+	struct timeval tv = { .tv_sec = 30 };
+	__u32 before, retained;
+	int rcvbuf = TLS_PAYLOAD_MAX_LEN;
+	int i;
+
+	if (self->notls)
+		SKIP(return, "no TLS support");
+
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVBUF,
+			     &rcvbuf, sizeof(rcvbuf)), 0);
+	ASSERT_EQ(setsockopt(self->cfd, SOL_SOCKET, SO_RCVTIMEO,
+			     &tv, sizeof(tv)), 0);
+	before = tls_rmem(_metadata, self->cfd);
+	ASSERT_EQ(send(self->fd, buf, sizeof(buf), MSG_DONTWAIT), sizeof(buf));
+	ASSERT_EQ(recv(self->cfd, buf, 1, MSG_PEEK), 1);
+	retained = tls_rmem(_metadata, self->cfd);
+	EXPECT_GE(retained, before + sizeof(buf));
+
+	for (i = 0; i < 8; i++) {
+		ASSERT_EQ(recv(self->cfd, buf, 1,
+			       MSG_PEEK | MSG_DONTWAIT), 1);
+		EXPECT_EQ(tls_rmem(_metadata, self->cfd), retained);
+	}
+	ASSERT_EQ(recv(self->cfd, buf, 1, MSG_DONTWAIT), 1);
+	EXPECT_EQ(tls_rmem(_metadata, self->cfd), retained);
+	ASSERT_EQ(recv(self->cfd, buf, sizeof(buf) - 1, MSG_DONTWAIT),
+		  sizeof(buf) - 1);
+	EXPECT_EQ(tls_rmem(_metadata, self->cfd), before);
+}
+
 /* The socket's O_NONBLOCK governs the record wait, as on a plain TCP
  * socket, even without SPLICE_F_NONBLOCK.
  */
-- 
2.43.0

