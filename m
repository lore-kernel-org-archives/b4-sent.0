MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tls-close-flush-v4-1-839fc34b4bda@certik.com>
X-B4-Tracking: v=1; b=H4sIANGSGmsC/yWMyw7CIBBFf6WZtZNQbG31V4wLHlPBEDAMNU2a/
 rugy3Ny79mBKXtiuHU7ZPp49ilWGE4dGKfik9DbyiCFvPSyF1gCowmJCZewssPzKK5ytPM8TRb
 q651p8duveIdIBR5/yat+kSmt1WZa1YLOKhrXFFO0JaWAzcNxfAGBLJp0mAAAAA==
X-Change-ID: 20261210-tls-close-flush-350925d8877d
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 09 Dec 2026 22:13:32 +0000
Subject: [PATCH net v4] tls: avoid blocking sends from workqueue context
To: netdev@vger.kernel.org
Cc: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Sabrina Dubroca <sd@queasysnail.net>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Vakul Garg <vakul.garg@nxp.com>, 
 Jiayuan Chen <jiayuan.chen@linux.dev>, 
 syzbot+ca1345cca66556f3d79b@syzkaller.appspotmail.com, security@kernel.org, 
 Neal Cardwell <ncardwell@google.com>, Kuniyuki Iwashima <kuniyu@google.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903633; l=18734;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=DE5TZ7fj3y/Qfeft4Hdx5n0kHf+RYcubYYpsh55mP0E=;
 b=zD9bnu22NewL+Fwe/e+l4uCdLKjidk/duWfCoZJwa+ZMvgGJG7qwaTmI8bF9sD7PxSisbFBru
 jCocWYpcYSYCTYAJraSRnumxELRBRJf3JEgHfbrSZ8li6eiZPooORu9
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tx_work_handler() can inherit flags from a blocking send. With an
infinite send timeout and a peer holding its window closed, the worker
can sleep indefinitely in sk_stream_wait_memory(). Use MSG_DONTWAIT
when the socket's send timeout is infinite. With a finite timeout,
retain each record's flags and its bounded wait. If a nonblocking push
gets -EAGAIN with empty TCP queues, retry one tick later because TCP's
synchronous write-space callback runs while TLS is splicing pages.

The last file reference can be dropped in delayed_fput or during task
exit. io_uring cancellation can drop it before PF_EXITING is set, when
PF_POSTCOREDUMP is already set. In these contexts, an infinite-timeout
close first pushes pending TLS records without waiting. A finite-timeout
close keeps each record's saved flags and wait. If either flush stops
with -EAGAIN, -EINTR or -ERESTARTSYS, force the remaining encrypted
records into TCP without waiting for send-buffer space. TCP can then
deliver them on the orphaned socket after the task exits.

The forced TCP send reserves memory for its new skbs and pending TLS
payload, as tcp_send_fin() does for its skb. It starts a fresh skb when
the TCP write tail is pure zero-copy, avoiding a forced charge for
unrelated data sent before TLS was installed. The extra forced charge
is bounded by the pending TLS data and the skbs needed to hold it.

This handoff succeeds when the skb and page allocations succeed. An
actual allocation failure can still make the forced send return before
TCP owns every record; close then frees the remainder. Retrying after
exit would require separate ownership of the socket and TLS context
and a deferred lower TCP close. Making allocations no-fail here could
instead block the exiting task indefinitely.

Reported-by: syzbot+ca1345cca66556f3d79b@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=ca1345cca66556f3d79b
Link: https://lore.kernel.org/netdev/20260227063231.168520-1-jiayuan.chen@linux.dev/
Fixes: a42055e8d2c3 ("net/tls: Add support for async encryption of records for performance")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v4:
- Use MSG_DONTWAIT in the worker only when the send timeout is
  infinite. A finite SO_SNDTIMEO keeps each record's flags and its
  bounded wait (Sashiko review).
- Cover the close flush when io_uring cancellation drops the last
  file reference during exit, before PF_EXITING is set. PF_POSTCOREDUMP
  is already set there (Sashiko review).
- Do not free records that sendmsg() already reported as sent. When the
  close flush of an exiting task or kthread stops, hand the remaining
  encrypted records to TCP with a new tcp_sendmsg_locked_force() that
  charges memory through sk_forced_mem_schedule(), as tcp_send_fin()
  does (Sashiko review). A finite timeout keeps its wait first.
- Start a fresh skb rather than downgrade a pure zero-copy TCP tail left
  by a pre-TLS MSG_ZEROCOPY send, so the forced charge stays bounded by
  the TLS data. State the loss that remains if a forced allocation fails.
- Drop the inaccurate inet_release() comparison from the commit
  message.
- Rebased on net/main f19082084d60.
- v3: https://lore.kernel.org/r/20261207-ktls-close-v3-v3-1-45861e42ea9f@certik.com

Changes in v3:
- Also use MSG_DONTWAIT for the close flush when the task is exiting
  (PF_EXITING). v2 kept it blocking there, and exit_group() or a
  thread-directed SIGKILL left the task in do_exit() (Willem de Bruijn).
- Rebased on net/main 229a3df3965f.
- v2: https://lore.kernel.org/r/20261128-ktls-close-v2a-v2-1-68a955cbbbcb@certik.com

Changes in v2:
- Also use MSG_DONTWAIT for the close flush when it runs in a kthread.
  v1 left it blocking, and a delayed_fput kworker could still hang
  there (Sashiko review).
- Requeue the work one tick later after -EAGAIN with empty TCP queues,
  where tls_write_space() skips the TLS callback (Sashiko review).
- Say that the worker wait is unbounded only with an infinite
  sk_sndtimeo.
- v1: https://lore.kernel.org/r/20261127-ktls-close-c-v1-1-1470bb718a8d@certik.com

Tested on one-CPU x86_64 UML with generic KASAN at net/main
f19082084d60, as uid 1000 with no capabilities or namespaces, over
loopback, stock against this patch:
- Exit without close() with an infinite timeout and the peer stopping
  reads for 3 s: both decrypted all 32,768 accepted bytes. Exit to reap
  took 3,013 ms on stock and 10 ms with this patch. After the reader
  drained, TCP showed no orphans, allocations or charged pages.
- Exit without close() with a 2 s SO_SNDTIMEO and a slow reader: stock
  and four final runs with this patch each decrypted all 32,768
  accepted bytes.
- io_uring POLL_ADD exit: stock stayed blocked after a second SIGKILL;
  this patch was reaped at the first check. Deferred fput left one
  blocked TLS close worker on stock and none with this patch.
- In the close-hang run, stock stayed in D state after SIGKILL and the
  closer with this patch exited. The sender-idle worker-EAGAIN run
  decrypted all 32,768 accepted bytes in both images.
- A pre-TLS MSG_ZEROCOPY send queued 228,675 raw bytes. With a
  test-only normal TCP skb allocation failure holding a pure-zero-copy
  tail, forced close sent the 1,053-byte encrypted TLS record and raised
  queued write memory by 2,013 bytes. The peer verified all raw data
  and decrypted all 1,024 TLS bytes; socket memory cleared after drain.
- A test-only forced TCP skb allocation failure returned -EAGAIN.
  Exit took 10 ms, but the peer decrypted only 16,384 of 32,768 bytes
  reported as accepted after reads resumed.
- 1,900 kTLS pairs with three peer-read rounds and a 30 s hold:
  stock had 1,024 busy events workers; this patch had none.
- W=1 builds with CONFIG_TLS=y, CONFIG_TLS=m and
  CONFIG_TLS_DEVICE=y. No KASAN, BUG or WARNING in any guest run.

Not covered: UML here has only synchronous crypto, so the empty-queue
requeue gap was identified from code and was not hit at runtime. Async
crypto and device offload were not exercised. The targeted forced-skb
failure exercised the allocation-failure return path; a real slab or
page allocator failure was not injected, nor was a retry after such a
failure implemented.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 include/net/tcp.h    |  1 +
 net/ipv4/tcp.c       | 34 +++++++++++++++++++++++++++-------
 net/tls/tls.h        |  6 +++---
 net/tls/tls_device.c |  6 +++---
 net/tls/tls_main.c   |  9 +++++----
 net/tls/tls_sw.c     | 39 +++++++++++++++++++++++++++++----------
 6 files changed, 68 insertions(+), 27 deletions(-)

diff --git a/include/net/tcp.h b/include/net/tcp.h
index 869e780fcb48..28704b8a9b7b 100644
--- a/include/net/tcp.h
+++ b/include/net/tcp.h
@@ -373,6 +373,7 @@ int tcp_v4_rcv(struct sk_buff *skb);
 void tcp_remove_empty_skb(struct sock *sk);
 int tcp_sendmsg(struct sock *sk, struct msghdr *msg, size_t size);
 int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size);
+int tcp_sendmsg_locked_force(struct sock *sk, struct msghdr *msg, size_t size);
 int tcp_sendmsg_fastopen(struct sock *sk, struct msghdr *msg, int *copied,
 			 size_t size, struct ubuf_info *uarg);
 void tcp_splice_eof(struct socket *sock);
diff --git a/net/ipv4/tcp.c b/net/ipv4/tcp.c
index 80de376a9d2e..30539ec24830 100644
--- a/net/ipv4/tcp.c
+++ b/net/ipv4/tcp.c
@@ -1043,6 +1043,13 @@ int tcp_wmem_schedule(struct sock *sk, int copy)
 	return min(copy, sk->sk_forward_alloc);
 }
 
+static int tcp_wmem_schedule_force(struct sock *sk, int copy, bool force)
+{
+	if (force)
+		sk_forced_mem_schedule(sk, copy);
+	return tcp_wmem_schedule(sk, copy);
+}
+
 void tcp_free_fastopen_req(struct tcp_sock *tp)
 {
 	if (tp->fastopen_req) {
@@ -1119,7 +1126,8 @@ void tcp_rate_check_app_limited(struct sock *sk)
 }
 EXPORT_SYMBOL_GPL(tcp_rate_check_app_limited);
 
-int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
+static int __tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg,
+				size_t size, bool force)
 {
 	struct net_devmem_dmabuf_binding *binding = NULL;
 	struct tcp_sock *tp = tcp_sk(sk);
@@ -1253,12 +1261,13 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 
 		trace_tcp_sendmsg_locked(sk, msg, skb, size_goal);
 
-		if (copy <= 0 || !tcp_skb_can_collapse_to(skb) ||
+		if (copy <= 0 || (force && skb_zcopy_pure(skb)) ||
+		    !tcp_skb_can_collapse_to(skb) ||
 		    unlikely(skb_frags_readable(skb) != !binding)) {
 			bool first_skb;
 
 new_segment:
-			if (!sk_stream_memory_free(sk))
+			if (!force && !sk_stream_memory_free(sk))
 				goto wait_for_space;
 
 			if (unlikely(process_backlog >= 16)) {
@@ -1268,7 +1277,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 			}
 			first_skb = tcp_rtx_and_write_queues_empty(sk);
 			skb = tcp_stream_alloc_skb(sk, sk->sk_allocation,
-						   first_skb);
+						   first_skb || force);
 			if (!skb)
 				goto wait_for_space;
 
@@ -1317,7 +1326,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 				skb_zcopy_downgrade_managed(skb);
 			}
 
-			copy = tcp_wmem_schedule(sk, copy);
+			copy = tcp_wmem_schedule_force(sk, copy, force);
 			if (!copy)
 				goto wait_for_space;
 
@@ -1345,7 +1354,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 				skb_shinfo(skb)->flags |= SKBFL_PURE_ZEROCOPY;
 
 			if (!skb_zcopy_pure(skb)) {
-				copy = tcp_wmem_schedule(sk, copy);
+				copy = tcp_wmem_schedule_force(sk, copy, force);
 				if (!copy)
 					goto wait_for_space;
 			}
@@ -1365,7 +1374,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 			/* Splice in data if we can; copy if we can't. */
 			if (tcp_downgrade_zcopy_pure(sk, skb))
 				goto wait_for_space;
-			copy = tcp_wmem_schedule(sk, copy);
+			copy = tcp_wmem_schedule_force(sk, copy, force);
 			if (!copy)
 				goto wait_for_space;
 
@@ -1457,8 +1466,19 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 
 	return err;
 }
+
+int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
+{
+	return __tcp_sendmsg_locked(sk, msg, size, false);
+}
 EXPORT_SYMBOL_GPL(tcp_sendmsg_locked);
 
+int tcp_sendmsg_locked_force(struct sock *sk, struct msghdr *msg, size_t size)
+{
+	return __tcp_sendmsg_locked(sk, msg, size, true);
+}
+EXPORT_SYMBOL_GPL(tcp_sendmsg_locked_force);
+
 int tcp_sendmsg(struct sock *sk, struct msghdr *msg, size_t size)
 {
 	int ret;
diff --git a/net/tls/tls.h b/net/tls/tls.h
index 60a37bdaaa25..b0eb8168ec3a 100644
--- a/net/tls/tls.h
+++ b/net/tls/tls.h
@@ -171,7 +171,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 
 int tls_device_sendmsg(struct sock *sk, struct msghdr *msg, size_t size);
 void tls_device_splice_eof(struct socket *sock);
-int tls_tx_records(struct sock *sk, int flags);
+int tls_tx_records(struct sock *sk, int flags, bool force);
 
 void tls_sw_write_space(struct sock *sk, struct tls_context *ctx);
 void tls_device_write_space(struct sock *sk, struct tls_context *ctx);
@@ -267,9 +267,9 @@ tls_device_decrypted(struct sock *sk, struct tls_context *tls_ctx)
 
 int tls_push_sg(struct sock *sk, struct tls_context *ctx,
 		struct scatterlist *sg, u16 first_offset,
-		int flags);
+		int flags, bool force);
 int tls_push_partial_record(struct sock *sk, struct tls_context *ctx,
-			    int flags);
+			    int flags, bool force);
 void tls_free_partial_record(struct sock *sk, struct tls_context *ctx);
 
 static inline bool tls_is_partially_sent_record(struct tls_context *ctx)
diff --git a/net/tls/tls_device.c b/net/tls/tls_device.c
index fa7170cd4fd1..abacc82086c3 100644
--- a/net/tls/tls_device.c
+++ b/net/tls/tls_device.c
@@ -307,7 +307,7 @@ static int tls_push_record(struct sock *sk,
 	sg_mark_end(&offload_ctx->sg_tx_data[record->num_frags - 1]);
 
 	/* all ready, send */
-	return tls_push_sg(sk, ctx, offload_ctx->sg_tx_data, 0, flags);
+	return tls_push_sg(sk, ctx, offload_ctx->sg_tx_data, 0, flags, false);
 }
 
 static void tls_device_record_close(struct sock *sk,
@@ -452,7 +452,7 @@ static int tls_push_data(struct sock *sk,
 
 	timeo = sock_sndtimeo(sk, flags & MSG_DONTWAIT);
 	if (tls_is_partially_sent_record(tls_ctx)) {
-		rc = tls_push_partial_record(sk, tls_ctx, flags);
+		rc = tls_push_partial_record(sk, tls_ctx, flags, false);
 		if (rc < 0)
 			return rc;
 	}
@@ -691,7 +691,7 @@ void tls_device_write_space(struct sock *sk, struct tls_context *ctx)
 		sk->sk_allocation = GFP_ATOMIC;
 		tls_push_partial_record(sk, ctx,
 					MSG_DONTWAIT | MSG_NOSIGNAL |
-					MSG_SENDPAGE_DECRYPTED);
+					MSG_SENDPAGE_DECRYPTED, false);
 		sk->sk_allocation = sk_allocation;
 	}
 }
diff --git a/net/tls/tls_main.c b/net/tls/tls_main.c
index d24e86e7f42d..5cdacb79e6bf 100644
--- a/net/tls/tls_main.c
+++ b/net/tls/tls_main.c
@@ -169,7 +169,7 @@ int tls_push_sg(struct sock *sk,
 		struct tls_context *ctx,
 		struct scatterlist *sg,
 		u16 first_offset,
-		int flags)
+		int flags, bool force)
 {
 	struct bio_vec bvec;
 	struct msghdr msg = {
@@ -190,7 +190,8 @@ int tls_push_sg(struct sock *sk,
 		bvec_set_page(&bvec, p, size, offset);
 		iov_iter_bvec(&msg.msg_iter, ITER_SOURCE, &bvec, 1, size);
 
-		ret = tcp_sendmsg_locked(sk, &msg, size);
+		ret = force ? tcp_sendmsg_locked_force(sk, &msg, size) :
+			      tcp_sendmsg_locked(sk, &msg, size);
 
 		if (ret != size) {
 			if (ret > 0) {
@@ -264,7 +265,7 @@ int tls_process_cmsg(struct sock *sk, struct msghdr *msg,
 }
 
 int tls_push_partial_record(struct sock *sk, struct tls_context *ctx,
-			    int flags)
+			    int flags, bool force)
 {
 	struct scatterlist *sg;
 	u16 offset;
@@ -273,7 +274,7 @@ int tls_push_partial_record(struct sock *sk, struct tls_context *ctx,
 	offset = ctx->partially_sent_offset;
 
 	ctx->partially_sent_record = NULL;
-	return tls_push_sg(sk, ctx, sg, offset, flags);
+	return tls_push_sg(sk, ctx, sg, offset, flags, force);
 }
 
 void tls_free_partial_record(struct sock *sk, struct tls_context *ctx)
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index 5f02d03a2d9c..b8579dc321fe 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -416,7 +416,7 @@ static void tls_free_open_rec(struct sock *sk)
 	}
 }
 
-int tls_tx_records(struct sock *sk, int flags)
+int tls_tx_records(struct sock *sk, int flags, bool force)
 {
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
 	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
@@ -433,7 +433,7 @@ int tls_tx_records(struct sock *sk, int flags)
 		else
 			tx_flags = flags;
 
-		rc = tls_push_partial_record(sk, tls_ctx, tx_flags);
+		rc = tls_push_partial_record(sk, tls_ctx, tx_flags, force);
 		if (rc)
 			goto tx_err;
 
@@ -457,7 +457,7 @@ int tls_tx_records(struct sock *sk, int flags)
 			msg_en = &rec->msg_encrypted;
 			rc = tls_push_sg(sk, tls_ctx,
 					 &msg_en->sg.data[msg_en->sg.curr],
-					 0, tx_flags);
+					 0, tx_flags, force);
 			if (rc)
 				goto tx_err;
 
@@ -713,7 +713,7 @@ static int tls_push_record(struct sock *sk, int flags,
 		return rc;
 	}
 
-	return tls_tx_records(sk, flags);
+	return tls_tx_records(sk, flags, false);
 }
 
 static int bpf_exec_tx_verdict(struct sk_msg *msg, struct sock *sk,
@@ -917,7 +917,7 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			/* Transmit if any encryptions have completed */
 			if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 				cancel_delayed_work(&ctx->tx_work.work);
-				tls_tx_records(sk, msg->msg_flags);
+				tls_tx_records(sk, msg->msg_flags, false);
 			}
 
 			continue;
@@ -977,7 +977,7 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			/* Transmit if any encryptions have completed */
 			if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 				cancel_delayed_work(&ctx->tx_work.work);
-				tls_tx_records(sk, msg->msg_flags);
+				tls_tx_records(sk, msg->msg_flags, false);
 			}
 		}
 
@@ -1015,7 +1015,7 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 	/* Transmit if any encryptions have completed */
 	if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 		cancel_delayed_work(&ctx->tx_work.work);
-		tls_tx_records(sk, msg->msg_flags);
+		tls_tx_records(sk, msg->msg_flags, false);
 	}
 
 end:
@@ -1096,7 +1096,7 @@ void tls_sw_splice_eof(struct socket *sock)
 	/* Transmit if any encryptions have completed */
 	if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 		cancel_delayed_work(&ctx->tx_work.work);
-		tls_tx_records(sk, 0);
+		tls_tx_records(sk, 0, false);
 	}
 
 unlock:
@@ -2337,11 +2337,20 @@ void tls_sw_release_resources_tx(struct sock *sk)
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
 	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
 	struct tls_rec *rec, *tmp;
+	bool exiting = current->flags &
+		(PF_KTHREAD | PF_POSTCOREDUMP | PF_EXITING);
+	int ret;
 
 	/* Wait for any pending async encryptions to complete */
 	tls_encrypt_async_wait(ctx);
 
-	tls_tx_records(sk, -1);
+	if (exiting && sock_sndtimeo(sk, false) == MAX_SCHEDULE_TIMEOUT)
+		ret = tls_tx_records(sk, MSG_DONTWAIT, false);
+	else
+		ret = tls_tx_records(sk, -1, false);
+	if (exiting && (ret == -EAGAIN || ret == -EINTR ||
+			ret == -ERESTARTSYS))
+		tls_tx_records(sk, MSG_DONTWAIT, true);
 
 	/* Free up un-sent records in tx_list. First, free
 	 * the partially sent record if any at head of tx_list.
@@ -2441,10 +2450,20 @@ static void tx_work_handler(struct work_struct *work)
 		return;
 
 	if (mutex_trylock(&tls_ctx->tx_lock)) {
+		bool retry;
+		int flags = -1;
+		int ret;
+
 		lock_sock(sk);
-		tls_tx_records(sk, -1);
+		if (sock_sndtimeo(sk, false) == MAX_SCHEDULE_TIMEOUT)
+			flags = MSG_DONTWAIT;
+		ret = tls_tx_records(sk, flags, false);
+		retry = ret == -EAGAIN && tcp_rtx_and_write_queues_empty(sk);
 		release_sock(sk);
 		mutex_unlock(&tls_ctx->tx_lock);
+		if (retry &&
+		    !test_and_set_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask))
+			schedule_delayed_work(&ctx->tx_work.work, 1);
 	} else if (!test_and_set_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 		/* Someone is holding the tx_lock, they will likely run Tx
 		 * and cancel the work on their way out of the lock section.
-- 
2.43.0

