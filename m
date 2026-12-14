MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-tls-close-nowait-v5-1-9c5a2faf9652@certik.com>
X-B4-Tracking: v=1; b=H4sIAMxUIGsC/yWMSw7CMAwFr1J5jaX8YMFVEIskdalRlKA4fKSqd
 yeB5Yzemw2EKpPAedqg0ouFS+5wPEwQV59vhDx3BqPMSRvtsCXBmIoQ5vL23NAqa73TC5FT0G+
 PSgt/fskLZGpw/Ut5hjvFNmJjFnxPhOpzXIcSynMrJeHwsO9f55OXPJkAAAA=
X-Change-ID: 20261214-tls-close-nowait-3033a41fee40
From: Dickson Wu <dickson.wu@certik.com>
Date: Mon, 14 Dec 2026 12:17:52 +0000
Subject: [PATCH net v5] tls: avoid blocking sends from workqueue context
To: netdev@vger.kernel.org
Cc: John Fastabend <john.fastabend@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, Sabrina Dubroca <sd@queasysnail.net>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Vakul Garg <vakul.garg@nxp.com>, 
 Jiayuan Chen <jiayuan.chen@linux.dev>, 
 syzbot+ca1345cca66556f3d79b@syzkaller.appspotmail.com, 
 Neal Cardwell <ncardwell@google.com>, Kuniyuki Iwashima <kuniyu@google.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797280972; l=20670;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=NoXcL1Q8rReQ1YDbjtO90dqK1DJSfeCKx246hFtF8wc=;
 b=3O91PuC5TNgkastPKJVoVhHI/8oILfwnAvKi1itBX1E43OR6ydExUPt+9jzqiHEt+SCD11EGY
 IiRtSloZrsXD7tZEz2P/r3aD5EjUwawE2qHOTcEHdJZGZLy9m4YG2fO
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tx_work_handler() can inherit flags from a blocking send. With a peer
holding its window closed, it can sleep in sk_stream_wait_memory()
while holding the TLS tx lock. A huge finite SO_SNDTIMEO still permits
that wait, and a concurrent timeout change can turn a finite timeout
sample into an infinite wait in TCP. Always add MSG_DONTWAIT when the
worker pushes records. Keep each record's saved flags, including
MSG_EOR, MSG_MORE and MSG_NOSIGNAL. If a nonblocking push gets -EAGAIN
with empty TCP queues, retry one tick later because TCP's synchronous
write-space callback runs while TLS is splicing pages. A foreground
send or splice can consume that retry before its own push also gets
-EAGAIN, so those flush sites must rearm the same retry.

The last file reference can be dropped in delayed_fput or during task
exit. io_uring cancellation can drop it before PF_EXITING is set; its
SQPOLL and io-wq threads have PF_IO_WORKER rather than PF_KTHREAD. The
TLS record flush in these contexts must not wait for peer reads, even
with a finite SO_SNDTIMEO. Push pending TLS records with MSG_DONTWAIT
and, if that stops with -EAGAIN, -EINTR or -ERESTARTSYS, force the
remaining encrypted records into TCP. TCP can deliver them on the
orphaned socket after the task exits. The lower TCP close still applies
its existing SO_LINGER policy.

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
Changes in v5:
- Always add MSG_DONTWAIT in the worker and in close contexts with no
  waiter, even for a finite send timeout. This also removes the
  worker's timeout re-read race and repeated finite waits on partial
  sends (Sashiko's v4 review).
- Include PF_IO_WORKER for io_uring SQPOLL and io-wq last fputs.
- Add only MSG_DONTWAIT to saved per-record flags for worker and
  no-waiter close flushes, preserving EOR, MORE and NOSIGNAL without
  changing ordinary send flag overrides (Sashiko's v4 review).
- Rearm the empty-TCP-queue retry when a foreground send or splice
  consumes the scheduled work and its own flush gets -EAGAIN.
- Update the existing forced-memory comment for the TLS caller.
- Rebased on net/main 548a0565220f.
- v4: https://lore.kernel.org/r/20261210-tls-close-flush-v4-1-839fc34b4bda@certik.com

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

Tested on one-CPU x86_64 UML with generic KASAN over loopback on
net/main 548a0565220f:
- The exit and huge-timeout (1e9-second SO_SNDTIMEO) reproducers each
  accepted and decrypted 32,768 bytes and reaped in 10 ms.
- Worker, timeout-toggle and MSG_EOR runs each accepted and decrypted
  32,768 bytes. The toggle run made 12,672 timeout changes during the
  hold. The SQPOLL last-fput run reaped in 11 ms.
- An ordinary synchronous io_uring completion fput remained asleep in
  sk_stream_wait_memory() after 2,203 ms, with __fput_sync() and the
  TLS close flush on its stack. A second SIGKILL reaped the task.
- W=1 UML builds with CONFIG_TLS=y and =m completed; the latter built
  net/tls/tls.ko. There was no warning in net/tls, net/ipv4 or
  include/net. The full TLS selftest with SM4 and ARIA enabled passed
  965/965, with no guest KASAN, BUG or WARNING.

UML used synchronous crypto and did not exercise TLS device offload.
The exact timeout re-read race was not isolated in these runs. Neither
was the foreground path that cancels a retry and then gets -EAGAIN.
A forced skb or page allocation failure can still leave accepted
records outside TCP; no retry after close is implemented. Ordinary
close errors outside the no-waiter contexts may also discard pending
TLS records. An io_uring synchronous completion fput in an ordinary
task can still wait in the TLS close flush, as any sleeping release
can there; this patch does not change that path.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.
---
 include/net/tcp.h    |  1 +
 net/ipv4/tcp.c       | 44 +++++++++++++++++++++++++-----------
 net/tls/tls.h        |  6 ++---
 net/tls/tls_device.c |  6 ++---
 net/tls/tls_main.c   |  9 ++++----
 net/tls/tls_sw.c     | 53 +++++++++++++++++++++++++++++---------------
 6 files changed, 78 insertions(+), 41 deletions(-)

diff --git a/include/net/tcp.h b/include/net/tcp.h
index c5348b358290..b783e80b8d54 100644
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
index 80de376a9d2e..df4983311bc0 100644
--- a/net/ipv4/tcp.c
+++ b/net/ipv4/tcp.c
@@ -899,12 +899,10 @@ ssize_t tcp_splice_read(struct socket *sock, loff_t *ppos,
 	return ret;
 }
 
-/* We allow to exceed memory limits for FIN packets to expedite
- * connection tear down and (memory) recovery.
- * Otherwise tcp_send_fin() could be tempted to either delay FIN
- * or even be forced to close flow without any FIN.
- * In general, we want to allow one skb per socket to avoid hangs
- * with edge trigger epoll()
+/* Exceed memory limits for FIN packets so teardown can proceed and
+ * reserve one skb per socket to avoid edge-triggered epoll stalls.
+ * A forced close send can also charge pending TLS records and their
+ * skbs, bounded by data already accepted by TLS.
  */
 void sk_forced_mem_schedule(struct sock *sk, int size)
 {
@@ -1043,6 +1041,13 @@ int tcp_wmem_schedule(struct sock *sk, int copy)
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
@@ -1119,7 +1124,8 @@ void tcp_rate_check_app_limited(struct sock *sk)
 }
 EXPORT_SYMBOL_GPL(tcp_rate_check_app_limited);
 
-int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
+static int __tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg,
+				size_t size, bool force)
 {
 	struct net_devmem_dmabuf_binding *binding = NULL;
 	struct tcp_sock *tp = tcp_sk(sk);
@@ -1253,12 +1259,13 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 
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
@@ -1268,7 +1275,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 			}
 			first_skb = tcp_rtx_and_write_queues_empty(sk);
 			skb = tcp_stream_alloc_skb(sk, sk->sk_allocation,
-						   first_skb);
+						   first_skb || force);
 			if (!skb)
 				goto wait_for_space;
 
@@ -1317,7 +1324,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 				skb_zcopy_downgrade_managed(skb);
 			}
 
-			copy = tcp_wmem_schedule(sk, copy);
+			copy = tcp_wmem_schedule_force(sk, copy, force);
 			if (!copy)
 				goto wait_for_space;
 
@@ -1345,7 +1352,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 				skb_shinfo(skb)->flags |= SKBFL_PURE_ZEROCOPY;
 
 			if (!skb_zcopy_pure(skb)) {
-				copy = tcp_wmem_schedule(sk, copy);
+				copy = tcp_wmem_schedule_force(sk, copy, force);
 				if (!copy)
 					goto wait_for_space;
 			}
@@ -1365,7 +1372,7 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 			/* Splice in data if we can; copy if we can't. */
 			if (tcp_downgrade_zcopy_pure(sk, skb))
 				goto wait_for_space;
-			copy = tcp_wmem_schedule(sk, copy);
+			copy = tcp_wmem_schedule_force(sk, copy, force);
 			if (!copy)
 				goto wait_for_space;
 
@@ -1457,8 +1464,19 @@ int tcp_sendmsg_locked(struct sock *sk, struct msghdr *msg, size_t size)
 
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
index 60a37bdaaa25..3c1f418a15b8 100644
--- a/net/tls/tls.h
+++ b/net/tls/tls.h
@@ -171,7 +171,7 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 
 int tls_device_sendmsg(struct sock *sk, struct msghdr *msg, size_t size);
 void tls_device_splice_eof(struct socket *sock);
-int tls_tx_records(struct sock *sk, int flags);
+int tls_tx_records(struct sock *sk, int flags, int extra_flags, bool force);
 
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
index 5f02d03a2d9c..5fad077e8c1b 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -416,7 +416,7 @@ static void tls_free_open_rec(struct sock *sk)
 	}
 }
 
-int tls_tx_records(struct sock *sk, int flags)
+int tls_tx_records(struct sock *sk, int flags, int extra_flags, bool force)
 {
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
 	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
@@ -428,12 +428,10 @@ int tls_tx_records(struct sock *sk, int flags)
 		rec = list_first_entry(&ctx->tx_list,
 				       struct tls_rec, list);
 
-		if (flags == -1)
-			tx_flags = rec->tx_flags;
-		else
-			tx_flags = flags;
+		tx_flags = flags == -1 ? rec->tx_flags : flags;
+		tx_flags |= extra_flags;
 
-		rc = tls_push_partial_record(sk, tls_ctx, tx_flags);
+		rc = tls_push_partial_record(sk, tls_ctx, tx_flags, force);
 		if (rc)
 			goto tx_err;
 
@@ -449,15 +447,13 @@ int tls_tx_records(struct sock *sk, int flags)
 	list_for_each_entry_safe(rec, tmp, &ctx->tx_list, list) {
 		/* Pairs with smp_store_release() in tls_encrypt_done() */
 		if (smp_load_acquire(&rec->tx_ready)) {
-			if (flags == -1)
-				tx_flags = rec->tx_flags;
-			else
-				tx_flags = flags;
+			tx_flags = flags == -1 ? rec->tx_flags : flags;
+			tx_flags |= extra_flags;
 
 			msg_en = &rec->msg_encrypted;
 			rc = tls_push_sg(sk, tls_ctx,
 					 &msg_en->sg.data[msg_en->sg.curr],
-					 0, tx_flags);
+					 0, tx_flags, force);
 			if (rc)
 				goto tx_err;
 
@@ -476,6 +472,19 @@ int tls_tx_records(struct sock *sk, int flags)
 	return rc;
 }
 
+static void tls_sw_tx_records_retry(struct sock *sk,
+				    struct tls_sw_context_tx *ctx,
+				    int flags, int extra_flags)
+{
+	int ret = tls_tx_records(sk, flags, extra_flags, false);
+
+	if (ret != -EAGAIN || !tcp_rtx_and_write_queues_empty(sk))
+		return;
+
+	set_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask);
+	mod_delayed_work(system_wq, &ctx->tx_work.work, 1);
+}
+
 static void tls_encrypt_done(void *data, int err)
 {
 	struct tls_sw_context_tx *ctx;
@@ -713,7 +722,7 @@ static int tls_push_record(struct sock *sk, int flags,
 		return rc;
 	}
 
-	return tls_tx_records(sk, flags);
+	return tls_tx_records(sk, flags, 0, false);
 }
 
 static int bpf_exec_tx_verdict(struct sk_msg *msg, struct sock *sk,
@@ -917,7 +926,8 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			/* Transmit if any encryptions have completed */
 			if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 				cancel_delayed_work(&ctx->tx_work.work);
-				tls_tx_records(sk, msg->msg_flags);
+				tls_sw_tx_records_retry(sk, ctx,
+							msg->msg_flags, 0);
 			}
 
 			continue;
@@ -977,7 +987,8 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			/* Transmit if any encryptions have completed */
 			if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 				cancel_delayed_work(&ctx->tx_work.work);
-				tls_tx_records(sk, msg->msg_flags);
+				tls_sw_tx_records_retry(sk, ctx,
+							msg->msg_flags, 0);
 			}
 		}
 
@@ -1015,7 +1026,7 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 	/* Transmit if any encryptions have completed */
 	if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 		cancel_delayed_work(&ctx->tx_work.work);
-		tls_tx_records(sk, msg->msg_flags);
+		tls_sw_tx_records_retry(sk, ctx, msg->msg_flags, 0);
 	}
 
 end:
@@ -1096,7 +1107,7 @@ void tls_sw_splice_eof(struct socket *sock)
 	/* Transmit if any encryptions have completed */
 	if (test_and_clear_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
 		cancel_delayed_work(&ctx->tx_work.work);
-		tls_tx_records(sk, 0);
+		tls_sw_tx_records_retry(sk, ctx, 0, 0);
 	}
 
 unlock:
@@ -2337,11 +2348,17 @@ void tls_sw_release_resources_tx(struct sock *sk)
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
 	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
 	struct tls_rec *rec, *tmp;
+	bool no_waiter = current->flags &
+		(PF_KTHREAD | PF_IO_WORKER | PF_POSTCOREDUMP | PF_EXITING);
+	int ret;
 
 	/* Wait for any pending async encryptions to complete */
 	tls_encrypt_async_wait(ctx);
 
-	tls_tx_records(sk, -1);
+	ret = tls_tx_records(sk, -1, no_waiter ? MSG_DONTWAIT : 0, false);
+	if (no_waiter && (ret == -EAGAIN || ret == -EINTR ||
+			  ret == -ERESTARTSYS))
+		tls_tx_records(sk, -1, MSG_DONTWAIT, true);
 
 	/* Free up un-sent records in tx_list. First, free
 	 * the partially sent record if any at head of tx_list.
@@ -2442,7 +2459,7 @@ static void tx_work_handler(struct work_struct *work)
 
 	if (mutex_trylock(&tls_ctx->tx_lock)) {
 		lock_sock(sk);
-		tls_tx_records(sk, -1);
+		tls_sw_tx_records_retry(sk, ctx, -1, MSG_DONTWAIT);
 		release_sock(sk);
 		mutex_unlock(&tls_ctx->tx_lock);
 	} else if (!test_and_set_bit(BIT_TX_SCHEDULED, &ctx->tx_bitmask)) {
-- 
2.43.0

