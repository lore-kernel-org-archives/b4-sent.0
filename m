MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-tls-peek-rmem-v10-1-8536984c0308@certik.com>
X-B4-Tracking: v=1; b=H4sIAMIFKWsC/yXMQQrCMBQE0KuUv/ZDE2yhXkVcJOloo21S8lMRS
 u9uost5zMxOguQhdGl2Snh78TGUoNpTQ24y4QH2YwHSre6V1orzLLwCL04LFh67s+2NHgaHjsp
 mTbj7z+/wSgGZbn+UzT7hcn2qNWsEbJMJbqokCGOOcebqdBxfVOfdS5cAAAA=
X-Change-ID: 20261221-tls-peek-rmem-d54b6a299ce5
From: Dickson Wu <dickson.wu@certik.com>
Date: Mon, 21 Dec 2026 11:11:03 +0000
Subject: [PATCH net v10] tls: charge decrypted records held on rx_list to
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797850562; l=44842;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=foEBSXor5T5kUWNbyKZWbojma714ACP5DS0hikEKLXc=;
 b=VO01j+l3m5YZfKPtXZ8hhMIBkk7WOctToIwahjdppu53z7IQKsqPyBjMF8dWzrjDLJzpK/PHR
 kkeP8ZnkAh5Acygh+OedTjelX6HbMmYyCgP1kzIVKi2KWD1hyb9jYBB
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSG_PEEK can retain decrypted records after TLS frees their ciphertext
skbs. The plaintext then escapes socket receive accounting and its
memory cgroup, so repeated peeks can reopen TCP's window while memory
grows.

Charge retained skbs and limit ordinary charges to sk_rcvbuf. Permit
one forced charge for a record already decrypted, and retry accounting
for uncharged retained records before decrypting another peek record.
A fixed receive buffer can yield a short prefix at this limit;
consuming data or enlarging the buffer permits progress. A stale forced
charge cannot cut a later peek short when the buffer has room. Include
the base skb in the charge for copy-mode records and clear the list
accounting when the receive context is purged. The INT_MAX snapshot can
race an unlocked TCP charge at a privileged near-INT_MAX receive buffer
size. Pending async ciphertext is outside this bound.

After flushing backlog and parsing queued ciphertext, a blocking
reader with copied bytes and retained plaintext asks TCP to update an
exhausted receive window before it sleeps. If no window opens, it
returns the prefix. A TLS-only callback wakes an armed reader if TCP
later closes the window. At a stable retention limit, later MSG_WAITALL
peeks copy the prefix and release the TLS reader while waiting. New
input or a receive-buffer increase wakes the peek; it reacquires the
reader lock and continues from the copied offset if the prefix is
intact. Consumption by another reader, a timeout, or a signal returns
the copied bytes. The nonnegative bound result preserves async
decryption errors and completed bytes.

Charge records returned to rx_list by splice and read_sock. After
freeing charged records, run TCP receive cleanup to advertise available
space. The parser excludes retained plaintext from its ciphertext
queue pressure. Plain TCP sockets receive no additional wakeups.

This bug was found and the fix prepared with AI coding tools (OpenAI
Codex agents, with review by Claude).

Fixes: 692d7b5d1f91 ("tls: Fix recvmsg() to be able to peek across multiple records")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v10:
- Address Sashiko's review of v9: use charged memory near the
  receive-buffer limit to decide a short blocking peek. Ask TCP to
  reopen an exhausted window before returning the prefix, avoiding
  an early return during a delayed ACK.
- Copy the readable prefix before a repeated bounded MSG_WAITALL peek
  waits. Release the TLS reader so another reader can consume it.
- Wake that peek when SO_RCVBUF grows using TLS socket operations.
  After a data or buffer wake, reacquire the reader and continue from
  the copied offset if the prefix is unchanged. A timeout, signal or
  concurrent consumption returns the copied bytes.
- Check the current capacity before decrypting after a forced charge;
  an old forced marker alone cannot end a later peek.
- Return a nonnegative retention-limit result so async decryption
  errors and completed bytes take precedence.
- Move the TLS window-wait pointer to writable context storage.
- Exclude retained plaintext from parser queue pressure and widen the
  subtraction before clamping it.
- Include the base skb in copy-mode charges and clear list accounting
  after the close-time purge.
- The shared near-INT_MAX receive-counter race remains; a checked
  increment requires a change to common socket accounting.
- This revision was prepared with AI coding tools (OpenAI Codex agents,
  with review by Claude).
- v9: https://lore.kernel.org/r/20261217-tls-peek-rmem-v9-1-26f5a9307f28@certik.com

Changes in v9:
- Address Sashiko's review of v7: flush backlog and parse queued
  ciphertext before checking TCP's current offered window at the wait.
- Return a short blocking peek or drain async records when that window
  is exhausted or advertised as zero. Notify only the armed TLS receive
  waiter through the TCP ULP if TCP later advertises zero; do not probe
  the state-changing TCP window selector or wake plain TCP waiters.
- Prevent a second forced charge while the marker is set; state the
  fixed-buffer short-peek limit and near-INT_MAX counter race.
- selftests: run the window-shrink case in a private network namespace;
  skip it when namespace creation lacks permission.
- Note the AI tool use in the changelog.
- v7: https://lore.kernel.org/r/20261215-tls-peek-rmem-v7-1-3d3de3e690c7@certik.com

Changes in v7:
- Fix the debug CI failure reported by Matthieu Baerts: assert the
  retained plaintext bound rather than aggregate sk_rmem_alloc, which
  can include newly queued TCP ciphertext. The test still catches
  unbounded peeks and blocking until SO_RCVTIMEO.
- v6: https://lore.kernel.org/r/20261215-tls-peek-rmem-v6-1-7fa5151a02c1@certik.com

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

Tested: net tip 8092f60a206, commit dd149cbffc35, x86_64 KASAN
KVM guest.
- Full TLS selftest suite: 992/992 pass, zero skips.
- tls_peek_blocking_window and peek_window_update: each 50/50 normal
  and 50/50 beside a pinned CPU hog, zero skips.
- Receive-buffer growth: a repeated WAITALL peek continued from
  1,523,712 to 2,621,440 bytes after SO_RCVBUF increased, in 103 ms.
- Repeated WAITALL peek with SO_RCVTIMEO: returned its 1,523,712-byte
  prefix after 1,033 ms with 0 ms thread CPU; a consuming reader woke
  a later peek in 100 ms.
- Already-zero delayed-ACK trace: with 150,080 bytes charged in a
  2 MiB buffer, receive cleanup opened the window from 0 to 65,536;
  the WAITALL peek waited about 1,025 ms.
- Late-closure trace: an open window reached zero after incomplete
  ciphertext arrived; the peek returned 16,384 bytes in 50 ms.
- Async bad-MAC peek: the first call returned EBADMSG.
- Plain TCP zero-window epoll probe: zero extra waiter runs and zero
  epoll returns.
- TCP packetdrill window-selection cases: six pass, IPv4, IPv6 and
  mapped IPv6 for allowed shrink and no-memory shrink.
- W=1 guest kernel and matching probe modules, and CONFIG_TLS=m kernel
  and tls.ko: builds completed without diagnostics. The module's
  vermagic names dd149cbffc35.
- checkpatch.pl --strict: 0 errors, 0 warnings, 0 checks.
 include/net/tcp.h                 |   1 +
 include/net/tls.h                 |  10 +
 net/ipv4/tcp.c                    |   2 +
 net/ipv4/tcp_output.c             |  14 +-
 net/tls/tls_main.c                |  39 ++++
 net/tls/tls_strp.c                |  18 +-
 net/tls/tls_sw.c                  | 338 +++++++++++++++++++++++++++---
 tools/testing/selftests/net/tls.c | 295 ++++++++++++++++++++++++++
 8 files changed, 687 insertions(+), 30 deletions(-)

diff --git a/include/net/tcp.h b/include/net/tcp.h
index d08e3092651..aba83e0a8f8 100644
--- a/include/net/tcp.h
+++ b/include/net/tcp.h
@@ -2894,6 +2894,7 @@ struct tcp_ulp_ops {
 	/* clone ulp */
 	void (*clone)(const struct request_sock *req, struct sock *newsk,
 		      const gfp_t priority);
+	void (*recv_window_closed)(struct sock *sk);
 
 	char		name[TCP_ULP_NAME_MAX];
 	struct module	*owner;
diff --git a/include/net/tls.h b/include/net/tls.h
index 660d86c9a28..6771abeca5f 100644
--- a/include/net/tls.h
+++ b/include/net/tls.h
@@ -132,14 +132,22 @@ struct tls_sw_context_rx {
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
+	u8 peek_bound_reported:1;
 	bool key_update_pending;
 	u8 empty_run;
+	u32 rx_list_revision;
+	u32 peek_bound_revision;
+	u32 peek_bound_rcvbuf;
+	u32 peek_bound_rcv_nxt;
+	u32 peek_bound_bytes;
 
 	struct tls_strparser strp;
 
@@ -235,6 +243,7 @@ struct tls_context {
 
 	int (*push_pending_record)(struct sock *sk, int flags);
 	void (*sk_write_space)(struct sock *sk);
+	void (*set_rcvbuf)(struct sock *sk, int val);
 
 	void *priv_ctx_tx;
 	void *priv_ctx_rx;
@@ -244,6 +253,7 @@ struct tls_context {
 	/* rw cache line */
 	struct cipher_context tx;
 	struct cipher_context rx;
+	struct wait_queue_entry *rx_window_wait;
 
 	struct scatterlist *partially_sent_record;
 	u16 partially_sent_offset;
diff --git a/net/ipv4/tcp.c b/net/ipv4/tcp.c
index f4a0afa862b..48201905a06 100644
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
diff --git a/net/ipv4/tcp_output.c b/net/ipv4/tcp_output.c
index f65637f6be5..f1e8e6033ef 100644
--- a/net/ipv4/tcp_output.c
+++ b/net/ipv4/tcp_output.c
@@ -267,6 +267,14 @@ void tcp_select_initial_window(const struct sock *sk, int __space, __u32 mss,
 		   min_t(__u32, U16_MAX << (*rcv_wscale), window_clamp));
 }
 
+static void tcp_notify_zero_window(struct sock *sk)
+{
+	const struct tcp_ulp_ops *ulp = inet_csk(sk)->icsk_ulp_ops;
+
+	if (ulp && ulp->recv_window_closed)
+		ulp->recv_window_closed(sk);
+}
+
 /* Chose a new window to advertise, update state in tcp_sock for the
  * socket, and return result with RFC1323 scaling applied.  The return
  * value can be stuffed directly into th->window for an outgoing
@@ -287,6 +295,8 @@ static u16 tcp_select_window(struct sock *sk)
 		tp->rcv_wnd = 0;
 		tp->rcv_wup = tp->rcv_nxt;
 		tcp_update_max_rcv_wnd_seq(tp);
+		if (old_win)
+			tcp_notify_zero_window(sk);
 		return 0;
 	}
 
@@ -327,8 +337,10 @@ static u16 tcp_select_window(struct sock *sk)
 	/* If we advertise zero window, disable fast path. */
 	if (new_win == 0) {
 		tp->pred_flags = 0;
-		if (old_win)
+		if (old_win) {
 			NET_INC_STATS(net, LINUX_MIB_TCPTOZEROWINDOWADV);
+			tcp_notify_zero_window(sk);
+		}
 	} else if (old_win == 0) {
 		NET_INC_STATS(net, LINUX_MIB_TCPFROMZEROWINDOWADV);
 	}
diff --git a/net/tls/tls_main.c b/net/tls/tls_main.c
index 002cc5613bd..38557f81031 100644
--- a/net/tls/tls_main.c
+++ b/net/tls/tls_main.c
@@ -942,6 +942,17 @@ struct tls_context *tls_ctx_create(struct sock *sk)
 	return ctx;
 }
 
+static void tls_set_rcvbuf(struct sock *sk, int val)
+{
+	struct tls_context *tls_ctx = tls_get_ctx(sk);
+	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_ctx);
+
+	tls_ctx->set_rcvbuf(sk, val);
+	if (ctx && ctx->peek_bound_reported &&
+	    READ_ONCE(sk->sk_rcvbuf) > ctx->peek_bound_rcvbuf)
+		wake_up_interruptible(sk_sleep(sk));
+}
+
 static void build_proto_ops(struct proto_ops ops[TLS_NUM_CONFIG][TLS_NUM_CONFIG],
 			    const struct proto_ops *base)
 {
@@ -954,11 +965,13 @@ static void build_proto_ops(struct proto_ops ops[TLS_NUM_CONFIG][TLS_NUM_CONFIG]
 	ops[TLS_BASE][TLS_SW  ].splice_read	= tls_sw_splice_read;
 	ops[TLS_BASE][TLS_SW  ].poll		= tls_sk_poll;
 	ops[TLS_BASE][TLS_SW  ].read_sock	= tls_sw_read_sock;
+	ops[TLS_BASE][TLS_SW].set_rcvbuf	= tls_set_rcvbuf;
 
 	ops[TLS_SW  ][TLS_SW  ] = ops[TLS_SW  ][TLS_BASE];
 	ops[TLS_SW  ][TLS_SW  ].splice_read	= tls_sw_splice_read;
 	ops[TLS_SW  ][TLS_SW  ].poll		= tls_sk_poll;
 	ops[TLS_SW  ][TLS_SW  ].read_sock	= tls_sw_read_sock;
+	ops[TLS_SW][TLS_SW].set_rcvbuf	= tls_set_rcvbuf;
 
 #ifdef CONFIG_TLS_DEVICE
 	ops[TLS_HW  ][TLS_BASE] = ops[TLS_BASE][TLS_BASE];
@@ -1074,6 +1087,7 @@ static int tls_init(struct sock *sk)
 	WRITE_ONCE(ctx->tx_conf, TLS_BASE);
 	WRITE_ONCE(ctx->rx_conf, TLS_BASE);
 	ctx->tx_max_payload_len = TLS_MAX_PAYLOAD_SIZE;
+	ctx->set_rcvbuf = sk->sk_socket->ops->set_rcvbuf;
 	update_sk_prot(sk, ctx);
 out:
 	write_unlock_bh(&sk->sk_callback_lock);
@@ -1224,6 +1238,30 @@ static struct pernet_operations tls_proc_ops = {
 	.exit = tls_exit_net,
 };
 
+static void tls_recv_window_closed(struct sock *sk)
+{
+	struct tls_context *tls_ctx = tls_get_ctx(sk);
+	struct wait_queue_entry *wait;
+	struct socket_wq *socket_wq;
+	unsigned long flags;
+
+	if (!tls_ctx)
+		return;
+	if (READ_ONCE(tls_ctx->rx_window_wait)) {
+		rcu_read_lock();
+		socket_wq = rcu_dereference(sk->sk_wq);
+		if (socket_wq) {
+			spin_lock_irqsave(&socket_wq->wait.lock, flags);
+			wait = READ_ONCE(tls_ctx->rx_window_wait);
+			if (wait)
+				woken_wake_function(wait, TASK_INTERRUPTIBLE, 0,
+						    NULL);
+			spin_unlock_irqrestore(&socket_wq->wait.lock, flags);
+		}
+		rcu_read_unlock();
+	}
+}
+
 static struct tcp_ulp_ops tcp_tls_ulp_ops __read_mostly = {
 	.name			= "tls",
 	.owner			= THIS_MODULE,
@@ -1231,6 +1269,7 @@ static struct tcp_ulp_ops tcp_tls_ulp_ops __read_mostly = {
 	.update			= tls_update,
 	.get_info		= tls_get_info,
 	.get_info_size		= tls_get_info_size,
+	.recv_window_closed	= tls_recv_window_closed,
 };
 
 static int __init tls_register(void)
diff --git a/net/tls/tls_strp.c b/net/tls/tls_strp.c
index 53d3256d011..2a42f878da2 100644
--- a/net/tls/tls_strp.c
+++ b/net/tls/tls_strp.c
@@ -389,16 +389,27 @@ static int tls_strp_read_copyin(struct tls_strparser *strp)
 
 static int tls_strp_read_copy(struct tls_strparser *strp, bool qshort)
 {
+	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_get_ctx(strp->sk));
+	struct tcp_sock *tp = tcp_sk(strp->sk);
 	struct skb_shared_info *shinfo;
 	struct page *page;
+	int rmem, threshold;
 	int need_spc, len;
 
 	/* If the rbuf is small or rcv window has collapsed to 0 we need
 	 * to read the data out. Otherwise the connection will stall.
 	 * Without pressure threshold of INT_MAX will never be ready.
 	 */
-	if (likely(qshort && !tcp_epollin_ready(strp->sk, INT_MAX)))
-		return 0;
+	if (likely(qshort)) {
+		rmem = max_t(s64, 0, (s64)atomic_read(&strp->sk->sk_rmem_alloc) -
+			     ctx->rx_list_rmem);
+		threshold = READ_ONCE(strp->sk->sk_rcvbuf);
+		threshold -= threshold >> 3;
+		if (!tcp_under_memory_pressure(strp->sk) &&
+		    rmem <= threshold &&
+		    tcp_receive_window(tp) > inet_csk(strp->sk)->icsk_ack.rcv_mss)
+			return 0;
+	}
 
 	shinfo = skb_shinfo(strp->anchor);
 
@@ -423,7 +434,8 @@ static int tls_strp_read_copy(struct tls_strparser *strp, bool qshort)
 
 	strp->anchor->len = 0;
 	strp->anchor->data_len = 0;
-	strp->anchor->truesize = round_up(need_spc, PAGE_SIZE);
+	strp->anchor->truesize = SKB_TRUESIZE(0) +
+				 round_up(need_spc, PAGE_SIZE);
 
 	tls_strp_read_copyin(strp);
 
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index 5f02d03a2d9..95e4594adfd 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -1110,10 +1110,16 @@ void tls_sw_splice_eof(struct socket *sock)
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
+	wait_queue_head_t *wq;
+	unsigned long irq_flags;
+	u32 reserve, rcvbuf;
+	bool armed;
 	long timeo;
 	int ret;
 
@@ -1165,14 +1171,52 @@ tls_rx_rec_wait(struct sock *sk, bool nonblock, bool released, bool has_copied)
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
-		add_wait_queue(sk_sleep(sk), &wait);
+		wq = sk_sleep(sk);
+		add_wait_queue(wq, &wait);
+		armed = retention_bound && has_copied && ctx->rx_list_rmem;
+		if (armed) {
+			spin_lock_irqsave(&wq->lock, irq_flags);
+			WRITE_ONCE(tls_ctx->rx_window_wait, &wait);
+			spin_unlock_irqrestore(&wq->lock, irq_flags);
+		}
 		sk_set_bit(SOCKWQ_ASYNC_WAITDATA, sk);
-		ret = sk_wait_event(sk, &timeo,
-				    tls_strp_msg_ready(ctx), &wait);
+		ret = sk_wait_event(sk, &timeo, tls_strp_msg_ready(ctx), &wait);
 		sk_clear_bit(SOCKWQ_ASYNC_WAITDATA, sk);
-		remove_wait_queue(sk_sleep(sk), &wait);
+		if (armed) {
+			spin_lock_irqsave(&wq->lock, irq_flags);
+			WRITE_ONCE(tls_ctx->rx_window_wait, NULL);
+			spin_unlock_irqrestore(&wq->lock, irq_flags);
+		}
+		remove_wait_queue(wq, &wait);
 
 		/* Handle signals */
 		if (signal_pending(current))
@@ -1668,7 +1712,7 @@ static void tls_rx_rec_done(struct tls_sw_context_rx *ctx)
  * true. Further, the records are removed from the rx_list if it is not a peek
  * case and the record has been consumed completely.
  */
-static int process_rx_list(struct tls_sw_context_rx *ctx,
+static int process_rx_list(struct sock *sk, struct tls_sw_context_rx *ctx,
 			   struct msghdr *msg,
 			   u8 *control,
 			   size_t skip,
@@ -1679,6 +1723,8 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	struct sk_buff *skb = skb_peek(&ctx->rx_list);
 	struct tls_msg *tlm;
 	ssize_t copied = 0;
+	bool freed = false;
+	bool progressed = false;
 	int err;
 
 	while (skip && skb) {
@@ -1719,6 +1765,9 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 		if (!is_peek) {
 			rxm->offset = rxm->offset + chunk;
 			rxm->full_len = rxm->full_len - chunk;
+			if (chunk && rxm->full_len)
+				WRITE_ONCE(ctx->rx_list_revision,
+					   ctx->rx_list_revision + 1);
 
 			/* Return if there is unconsumed data in the record */
 			if (rxm->full_len - skip)
@@ -1737,6 +1786,12 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 
 		if (!is_peek) {
 			__skb_unlink(skb, &ctx->rx_list);
+			WRITE_ONCE(ctx->rx_list_revision,
+				   ctx->rx_list_revision + 1);
+			progressed = true;
+			if (skb->sk)
+				ctx->rx_list_rmem -= skb->truesize;
+			freed |= !!skb->sk;
 			consume_skb(skb);
 		}
 
@@ -1745,6 +1800,10 @@ static int process_rx_list(struct tls_sw_context_rx *ctx,
 	err = 0;
 
 out:
+	if (freed)
+		__tcp_cleanup_rbuf(sk, 1);
+	if (progressed)
+		wake_up_interruptible(sk_sleep(sk));
 	return copied ? : err;
 more:
 	if (more)
@@ -1840,6 +1899,112 @@ static void tls_rx_reader_unlock(struct sock *sk, struct tls_sw_context_rx *ctx)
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
+	if (skb)
+		WRITE_ONCE(ctx->rx_list_revision, ctx->rx_list_revision + 1);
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
+	WRITE_ONCE(ctx->rx_list_revision, ctx->rx_list_revision + 1);
+	if (charged)
+		__tcp_cleanup_rbuf(sk, 1);
+	wake_up_interruptible(sk_sleep(sk));
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
+}
+
+struct tls_peek_state {
+	u32 revision;
+	u32 rcvbuf;
+	u32 rcv_nxt;
+};
+
+static bool tls_peek_ready(struct sock *sk, struct tls_sw_context_rx *ctx,
+			   const struct tls_peek_state *state)
+{
+	return READ_ONCE(ctx->rx_list_revision) != state->revision ||
+	       READ_ONCE(sk->sk_rcvbuf) > state->rcvbuf ||
+	       READ_ONCE(tcp_sk(sk)->rcv_nxt) != state->rcv_nxt ||
+	       READ_ONCE(sk->sk_err) ||
+	       READ_ONCE(sk->sk_shutdown) & RCV_SHUTDOWN;
+}
+
 int tls_sw_recvmsg(struct sock *sk,
 		   struct msghdr *msg,
 		   size_t len,
@@ -1855,13 +2020,19 @@ int tls_sw_recvmsg(struct sock *sk,
 	struct tls_msg *tlm;
 	ssize_t copied = 0;
 	ssize_t peeked = 0;
+	size_t prefix = 0;
 	bool async = false;
 	int target, err;
 	bool is_kvec = iov_iter_is_kvec(&msg->msg_iter);
 	bool is_peek = flags & MSG_PEEK;
 	bool rx_more = false;
 	bool released = true;
+	bool async_retry = false;
+	bool bound_short = false;
+	bool repeat_bound = false;
 	bool zc_capable;
+	long timeo = 0;
+	struct tls_peek_state state;
 
 	if (unlikely(flags & MSG_ERRQUEUE))
 		return sock_recv_errqueue(sk, msg, len, SOL_IP, IP_RECVERR);
@@ -1869,41 +2040,119 @@ int tls_sw_recvmsg(struct sock *sk,
 	err = tls_rx_reader_lock(sk, ctx, flags & MSG_DONTWAIT);
 	if (err < 0)
 		return err;
+	if (is_peek && flags & MSG_WAITALL && !(flags & MSG_DONTWAIT) &&
+	    len > ctx->peek_bound_bytes && ctx->peek_bound_reported) {
+		state.revision = ctx->peek_bound_revision;
+		state.rcvbuf = ctx->peek_bound_rcvbuf;
+		state.rcv_nxt = ctx->peek_bound_rcv_nxt;
+		repeat_bound = !tls_peek_ready(sk, ctx, &state);
+		if (!repeat_bound)
+			ctx->peek_bound_reported = 0;
+	}
 
+retry_rx_list:
 	/* If crypto failed the connection is broken */
 	err = ctx->async_wait.err;
 	if (err)
 		goto end;
 
 	/* Process pending decrypted records. It must be non-zero-copy */
-	err = process_rx_list(ctx, msg, &control, 0, len, is_peek, &rx_more);
+	err = process_rx_list(sk, ctx, msg, &control, prefix, len - copied, is_peek,
+			      &rx_more);
 	if (err < 0)
 		goto end;
 
 	/* process_rx_list() will set @control if it processed any records */
-	copied = err;
+	copied += err;
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
 	if (len <= copied || rx_more ||
 	    (control && control != TLS_RECORD_TYPE_DATA))
 		goto end;
+	if (repeat_bound && copied) {
+		timeo = sock_rcvtimeo(sk, false);
+		state.revision = ctx->rx_list_revision;
+		state.rcvbuf = READ_ONCE(sk->sk_rcvbuf);
+		state.rcv_nxt = tcp_sk(sk)->rcv_nxt;
+		tls_rx_reader_unlock(sk, ctx);
+		err = wait_event_interruptible_timeout(*sk_sleep(sk),
+						       tls_peek_ready(sk, ctx, &state),
+						       timeo);
+		if (err <= 0)
+			return copied;
+		err = tls_rx_reader_lock(sk, ctx, flags & MSG_DONTWAIT);
+		if (err < 0)
+			return copied;
+		if (ctx->rx_list_revision != state.revision) {
+			err = 0;
+			goto end;
+		}
+		prefix = copied;
+		repeat_bound = false;
+		ctx->peek_bound_reported = 0;
+		goto retry_rx_list;
+	}
 
 	target = sock_rcvlowat(sk, flags & MSG_WAITALL, len);
 	len = len - copied;
 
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
+			bound_short = retention_bound;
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
+				if (!head->sk) {
+					bound_short = true;
+					goto recv_end;
+				}
+			}
+			if (tail && !tail->sk) {
+				tls_rx_list_charge_queued(sk, ctx, tail);
+				if (!tail->sk) {
+					bound_short = true;
+					goto recv_end;
+				}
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
+				bound_short = true;
+				goto recv_end;
+			}
+		}
 
 		to_decrypt = rxm->full_len - prot->overhead_size;
 
@@ -1937,7 +2186,7 @@ int tls_sw_recvmsg(struct sock *sk,
 			DEBUG_NET_WARN_ON_ONCE(darg.zc);
 			tls_rx_rec_done(ctx);
 put_on_rx_list_err:
-			__skb_queue_tail(&ctx->rx_list, darg.skb);
+			tls_rx_list_add(sk, ctx, darg.skb, false, true);
 			goto recv_end;
 		}
 
@@ -1967,7 +2216,18 @@ int tls_sw_recvmsg(struct sock *sk,
 put_on_rx_list:
 				decrypted += chunk;
 				len -= chunk;
-				__skb_queue_tail(&ctx->rx_list, skb);
+				if (tls_rx_list_add(sk, ctx, skb, false,
+						    !async || is_peek)) {
+					async_retry = async && !is_peek;
+					bound_short = is_peek;
+					goto recv_end;
+				}
+				if (ctx->rx_list_rmem >=
+				    READ_ONCE(sk->sk_rcvbuf)) {
+					async_retry = async && !is_peek;
+					bound_short = is_peek;
+					goto recv_end;
+				}
 				if (unlikely(control != TLS_RECORD_TYPE_DATA))
 					break;
 				continue;
@@ -2021,19 +2281,42 @@ int tls_sw_recvmsg(struct sock *sk,
 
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
+	if (bound_short && is_peek && flags & MSG_WAITALL &&
+	    copied && copied < target && err >= 0) {
+		ctx->peek_bound_reported = 1;
+		ctx->peek_bound_revision = ctx->rx_list_revision;
+		ctx->peek_bound_rcvbuf = READ_ONCE(sk->sk_rcvbuf);
+		ctx->peek_bound_rcv_nxt = tcp_sk(sk)->rcv_nxt;
+		ctx->peek_bound_bytes = copied;
+	}
 
 end:
+	sk_mem_reclaim(sk);
+	tls_rx_list_charge_tail(sk, ctx);
+	if (skb_queue_empty(&ctx->rx_list))
+		ctx->rx_list_forced = 0;
 	tls_rx_reader_unlock(sk, ctx);
 	return copied ? : err;
 }
@@ -2067,11 +2350,11 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 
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
 
@@ -2098,7 +2381,7 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 		if (rxm->full_len)
 			break;
 
-		consume_skb(skb);
+		tls_rx_list_free(sk, ctx, skb);
 	}
 
 	chunk = min_t(unsigned int, rxm->full_len, len);
@@ -2112,14 +2395,14 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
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
 
@@ -2156,13 +2439,14 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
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
 
@@ -2196,7 +2480,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 		 * here instead.
 		 */
 		if (rxm->full_len == 0) {
-			consume_skb(skb);
+			tls_rx_list_free(sk, ctx, skb);
 			continue;
 		}
 
@@ -2210,9 +2494,9 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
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
 
@@ -2221,7 +2505,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 	return copied ? : err;
 
 read_sock_requeue:
-	__skb_queue_head(&ctx->rx_list, skb);
+	tls_rx_list_add(sk, ctx, skb, true, true);
 	goto read_sock_end;
 }
 
@@ -2380,6 +2664,8 @@ void tls_sw_release_resources_rx(struct sock *sk)
 
 	if (ctx->aead_recv) {
 		__skb_queue_purge(&ctx->rx_list);
+		ctx->rx_list_rmem = 0;
+		ctx->rx_list_forced = 0;
 		crypto_free_aead(ctx->aead_recv);
 		tls_strp_stop(&ctx->strp);
 		/* If tls_sw_strparser_arm() was not called (cleanup paths)
diff --git a/tools/testing/selftests/net/tls.c b/tools/testing/selftests/net/tls.c
index 59e403b5f12..cd7df074313 100644
--- a/tools/testing/selftests/net/tls.c
+++ b/tools/testing/selftests/net/tls.c
@@ -7,19 +7,26 @@
 #include <error.h>
 #include <fcntl.h>
 #include <poll.h>
+#include <sched.h>
 #include <stdio.h>
 #include <stdlib.h>
+#include <time.h>
 #include <unistd.h>
 
+#include <net/if.h>
+
 #include <linux/tls.h>
 #include <linux/tcp.h>
 #include <linux/socket.h>
+#include <linux/sock_diag.h>
 
 #include <sys/epoll.h>
+#include <sys/ioctl.h>
 #include <sys/types.h>
 #include <sys/sendfile.h>
 #include <sys/socket.h>
 #include <sys/stat.h>
+#include <sys/wait.h>
 
 #include "kselftest_harness.h"
 
@@ -109,6 +116,24 @@ static void memrnd(void *s, size_t n)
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
@@ -889,6 +914,276 @@ TEST_F(tls, splice_to_pipe)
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
+	struct ifreq ifr = { .ifr_name = "lo" };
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
+	int fd, cfd, netfd, ns_status;
+	int prior, written, close_err, rcvbuf = 1 << 20, status = 0;
+
+	tls_crypto_info_init(TLS_1_2_VERSION, TLS_CIPHER_AES_GCM_128,
+			     &keys, 0);
+	ns_status = unshare(CLONE_NEWNET);
+	if (ns_status && (errno == EPERM || errno == EINVAL))
+		SKIP(return, "network namespace unavailable");
+	ASSERT_EQ(ns_status, 0);
+	netfd = socket(AF_INET, SOCK_DGRAM, 0);
+	ASSERT_GE(netfd, 0);
+	ASSERT_EQ(ioctl(netfd, SIOCGIFFLAGS, &ifr), 0);
+	ifr.ifr_flags |= IFF_UP;
+	ASSERT_EQ(ioctl(netfd, SIOCSIFFLAGS, &ifr), 0);
+	close(netfd);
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
+	EXPECT_LE(peeked, rcvbuf + TLS_PAYLOAD_MAX_LEN);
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

