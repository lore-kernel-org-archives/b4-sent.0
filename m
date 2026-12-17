From: Martin Belanger <martin.nvme.dev@gmail.com>
Date: Thu, 17 Dec 2026 08:28:26 -0500
Subject: [PATCH RFC net-next v3 2/4] tls: let an in-kernel handler perform
 KeyUpdate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-keyupdate-handshake-rfc-v3-2-e45efc101fde@gmail.com>
References: <20261217-keyupdate-handshake-rfc-v3-0-e45efc101fde@gmail.com>
In-Reply-To: <20261217-keyupdate-handshake-rfc-v3-0-e45efc101fde@gmail.com>
To: Sabrina Dubroca <sd@queasysnail.net>, 
 John Fastabend <john.fastabend@gmail.com>, Jakub Kicinski <kuba@kernel.org>, 
 Chuck Lever <cel@kernel.org>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Willem de Bruijn <willemb@google.com>, 
 Donald Hunter <donald.hunter@gmail.com>, 
 =?utf-8?q?Asbj=C3=B8rn_Sloth_T=C3=B8nnesen?= <ast@fiberby.net>, 
 Hannes Reinecke <hare@kernel.org>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Eric Biggers <ebiggers@kernel.org>, "Jason A. Donenfeld" <Jason@zx2c4.com>, 
 Ard Biesheuvel <ardb@kernel.org>, Herbert Xu <herbert@gondor.apana.org.au>, 
 Alistair Francis <alistair.francis@wdc.com>, 
 David Laight <david.laight.linux@gmail.com>, 
 Martin Belanger <martin.nvme.dev@gmail.com>, netdev@vger.kernel.org, 
 kernel-tls-handshake@lists.linux.dev, linux-nvme@lists.infradead.org, 
 linux-crypto@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Belanger <martin.belanger@dell.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797514132; l=11640;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=lZJFsNxjnA5yPOqek+ub9P8LKZd6ZvZsCVjEL7rwJ6M=;
 b=xrUALfZKO4RejJBaSaE1sqKgMX68JiAUbU/tlGSEWytPnoPID7LZ94AvddV0Zgtltas9WlAxB
 QE9obwWxPFoAhtxkoN4MIgrOoofnHs5/gT+eb76vyilZpS6Hc0LV87k
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Martin Belanger <martin.belanger@dell.com>

After a handshake through net/handshake, a kernel consumer owns the
socket. A KeyUpdate from the peer then stops the connection: no user
space reads the record or installs the next key.

Add struct tls_handshake_ops for an in-kernel handler. kTLS calls
rx_record() for each received handshake record. It calls tx_record()
before a data record, when the TX key has protected as many records as
the handler allows. The handler does the whole rekey in these calls. For
that, kTLS passes it two functions: one sends a KeyUpdate and installs
the next TX key, the other installs the next RX key. Both run under the
locks kTLS already holds, so no other record can get between the
KeyUpdate and the new key. They are function pointers because the
handler in net/handshake is built in, and TLS can be a module.

A KeyUpdate the handler consumes does not reach the reader. It does not
count as an empty record. The handler limits how many it accepts.

The handler stays attached until the socket is closed. Meanwhile TLS_TX
and TLS_RX fail with -EBUSY: a key set from user space would not match
the secrets of the handler, and sending a KeyUpdate can release the
socket lock.

tls_finish_key_update() now does nothing when no KeyUpdate is pending.
The in-kernel rekey installs the key while the KeyUpdate record is still
queued, and must not wake up readers for it. User space that sets TLS_RX
without a pending KeyUpdate does not get this wake-up either.

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
 include/net/tls.h  |  54 +++++++++++++++++++++++++++
 net/tls/tls_main.c |  11 +++++-
 net/tls/tls_sw.c   | 108 ++++++++++++++++++++++++++++++++++++++++++++++++++++-
 3 files changed, 170 insertions(+), 3 deletions(-)

diff --git a/include/net/tls.h b/include/net/tls.h
index 0b001b8ab1c3..cf95602b2096 100644
--- a/include/net/tls.h
+++ b/include/net/tls.h
@@ -225,6 +225,58 @@ struct tls_prot_info {
 	u16 tail_size;
 };
 
+/**
+ * struct tls_rekey_ops - what kTLS does for a handshake handler
+ * @send_key_update: send @msg, a KeyUpdate record, with the current TX key
+ *	and then install @next. If the record could not be encrypted, e.g.
+ *	-EAGAIN, the current key stays in use and the handler can try again
+ *	at the next tx_record() call. Any later error ends the connection.
+ *	Only for use in tx_record().
+ * @install_rx_key: install @next for the records after the current one.
+ *	Only for use in rx_record().
+ */
+struct tls_rekey_ops {
+	int (*send_key_update)(struct sock *sk, struct msghdr *msg,
+			       size_t size, struct tls_crypto_info *next);
+	int (*install_rx_key)(struct sock *sk, struct tls_crypto_info *next);
+};
+
+/**
+ * struct tls_handshake_ops - in-kernel handler of post-handshake messages
+ * @rx_record: handle a received handshake record. Return 1 if the handler
+ *	consumed it, 0 to pass it to the reader, or a negative errno to end
+ *	the connection.
+ * @tx_record: the TX key reached the @tx_limit of the handler: send a
+ *	KeyUpdate and install the next key. @flags are the flags of the
+ *	current send. Return 0 to go on with the data, or a negative errno.
+ * @release: free @priv, when the socket is closed.
+ *
+ * All calls are made with the socket locked, tx_record() also with
+ * tx_lock held.
+ */
+struct tls_handshake_ops {
+	int (*rx_record)(struct sock *sk, void *priv, struct sk_buff *skb,
+			 const struct tls_rekey_ops *rekey);
+	int (*tx_record)(struct sock *sk, void *priv, int flags,
+			 const struct tls_rekey_ops *rekey);
+	void (*release)(void *priv);
+};
+
+/**
+ * struct tls_handshake_handler - the in-kernel handshake handler of a socket
+ * @ops: the handler, NULL if none is attached
+ * @priv: private data of the handler
+ * @tx_limit: call tx_record() before the next data record once the TX key
+ *	has protected this many records. 0: before the next data record.
+ *
+ * Protected by the socket lock.
+ */
+struct tls_handshake_handler {
+	const struct tls_handshake_ops *ops;
+	void *priv;
+	u64 tx_limit;
+};
+
 struct tls_context {
 	/* read-only cache line */
 	struct tls_prot_info prot_info;
@@ -267,6 +319,8 @@ struct tls_context {
 	union tls_crypto_context crypto_send;
 	union tls_crypto_context crypto_recv;
 
+	struct tls_handshake_handler handshake;
+
 	struct list_head list;
 	refcount_t refcount;
 	struct rcu_head rcu;
diff --git a/net/tls/tls_main.c b/net/tls/tls_main.c
index 7b117caf7602..5b6e42da76e4 100644
--- a/net/tls/tls_main.c
+++ b/net/tls/tls_main.c
@@ -356,6 +356,11 @@ static void tls_sk_proto_cleanup(struct sock *sk,
 		tls_device_offload_cleanup_rx(sk);
 		TLS_DEC_STATS(sock_net(sk), LINUX_MIB_TLSCURRRXDEVICE);
 	}
+
+	if (ctx->handshake.ops) {
+		ctx->handshake.ops->release(ctx->handshake.priv);
+		memset(&ctx->handshake, 0, sizeof(ctx->handshake));
+	}
 }
 
 static void tls_sk_proto_close(struct sock *sk, long timeout)
@@ -715,9 +720,11 @@ static int do_tls_setsockopt_conf(struct sock *sk, sockptr_t optval,
 
 	if (TLS_CRYPTO_INFO_READY(crypto_info)) {
 		/* Currently we only support setting crypto info more
-		 * than one time for TLS 1.3
+		 * than one time for TLS 1.3. An in-kernel handshake
+		 * handler owns the keys of its socket.
 		 */
-		if (crypto_info->version != TLS_1_3_VERSION) {
+		if (crypto_info->version != TLS_1_3_VERSION ||
+		    ctx->handshake.ops) {
 			TLS_INC_STATS(sock_net(sk), tx ? LINUX_MIB_TLSTXREKEYERROR
 						       : LINUX_MIB_TLSRXREKEYERROR);
 			return -EBUSY;
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index a1c31398d763..26fcce32b17f 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -40,6 +40,7 @@
 #include <linux/module.h>
 #include <linux/kernel.h>
 #include <linux/splice.h>
+#include <linux/unaligned.h>
 #include <crypto/aead.h>
 
 #include <net/strparser.h>
@@ -785,6 +786,9 @@ static int tls_sw_sendmsg_splice(struct sock *sk, struct msghdr *msg,
 	return 0;
 }
 
+/* Passed to the in-kernel handshake handler */
+static const struct tls_rekey_ops tls_sw_rekey_ops;
+
 static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 				 size_t size)
 {
@@ -827,6 +831,25 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			goto send_end;
 		}
 
+		/* Update the key before this data if the limit is reached.
+		 *
+		 * A KeyUpdate cannot go into a record that already has data.
+		 * An open record can be empty: a previous send allocated it
+		 * and then failed, e.g. because the send buffer was full.
+		 */
+		if (tls_ctx->handshake.ops &&
+		    record_type == TLS_RECORD_TYPE_DATA &&
+		    (!ctx->open_rec || !ctx->open_rec->msg_plaintext.sg.size) &&
+		    get_unaligned_be64(tls_ctx->tx.rec_seq) >=
+		    tls_ctx->handshake.tx_limit) {
+			ret = tls_ctx->handshake.ops->tx_record(sk,
+						tls_ctx->handshake.priv,
+						msg->msg_flags,
+						&tls_sw_rekey_ops);
+			if (ret)
+				goto send_end;
+		}
+
 		if (ctx->open_rec)
 			rec = ctx->open_rec;
 		else
@@ -1027,6 +1050,47 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 	return copied > 0 ? copied : ret;
 }
 
+static int tls_sw_send_key_update(struct sock *sk, struct msghdr *msg,
+				  size_t size, struct tls_crypto_info *next)
+{
+	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_get_ctx(sk));
+	int ret;
+
+	/* A control record closes the open record first, so all data
+	 * written so far goes out with the current key, ahead of it.
+	 */
+	ret = tls_sw_sendmsg_locked(sk, msg, size);
+	if (ret < 0)
+		return ret;
+
+	/* The length counts the bytes taken from @msg. It does not tell
+	 * that the record was encrypted, or that TCP accepted it.
+	 */
+	if (ret != size || ctx->open_rec || sk->sk_err ||
+	    sk->sk_shutdown & SEND_SHUTDOWN)
+		ret = sk->sk_err ? -sk->sk_err : -EPIPE;
+	else
+		ret = tls_encrypt_async_wait(ctx);
+	if (!ret)
+		ret = tls_install_crypto_info(sk, 1, next);
+	if (ret) {
+		TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSTXREKEYERROR);
+		tls_err_abort(sk, ret);
+	}
+
+	return ret;
+}
+
+static int tls_sw_install_rx_key(struct sock *sk, struct tls_crypto_info *next)
+{
+	return tls_install_crypto_info(sk, 0, next);
+}
+
+static const struct tls_rekey_ops tls_sw_rekey_ops = {
+	.send_key_update	= tls_sw_send_key_update,
+	.install_rx_key		= tls_sw_install_rx_key,
+};
+
 int tls_sw_sendmsg(struct sock *sk, struct msghdr *msg, size_t size)
 {
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
@@ -1554,6 +1618,9 @@ tls_decrypt_device(struct sock *sk, struct msghdr *msg,
 	return 1;
 }
 
+/* Return 1 if the in-kernel handler consumed the record, 0 to pass the
+ * record to the reader, or a negative errno.
+ */
 static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 				   struct sk_buff *skb)
 {
@@ -1565,6 +1632,24 @@ static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 	if (likely(tlm->control != TLS_RECORD_TYPE_HANDSHAKE))
 		return 0;
 
+	/* With an in-kernel handler, the KeyUpdate is handled here: the
+	 * handler installs the next RX key, and the record is not passed
+	 * to the reader. Without one, user space has to set the new key.
+	 */
+	if (ctx->handshake.ops) {
+		err = ctx->handshake.ops->rx_record(sk, ctx->handshake.priv,
+						    skb, &tls_sw_rekey_ops);
+		if (err > 0)
+			TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSRXREKEYRECEIVED);
+		if (err < 0) {
+			TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSRXREKEYERROR);
+			tls_err_abort(sk, err);
+			/* callers free the record only on success */
+			consume_skb(skb);
+		}
+		return err;
+	}
+
 	if (rxm->full_len < 1)
 		return 0;
 
@@ -1585,7 +1670,8 @@ static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 }
 
 /* On decrypt failure the connection is aborted (sk_err set) before
- * returning a negative errno.
+ * returning a negative errno. Return 1 for a record the kernel consumed
+ * (a KeyUpdate): the caller frees it and does not pass it to the user.
  */
 static int tls_rx_one_record(struct sock *sk, struct msghdr *msg,
 			     struct tls_decrypt_arg *darg)
@@ -1926,6 +2012,11 @@ int tls_sw_recvmsg(struct sock *sk,
 		err = tls_rx_one_record(sk, msg, &darg);
 		if (err < 0)
 			goto recv_end;
+		if (err > 0) {
+			tls_rx_rec_done(ctx);
+			consume_skb(darg.skb);
+			continue;
+		}
 
 		async |= darg.async;
 
@@ -2086,6 +2177,10 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 				goto splice_read_end;
 
 			tls_rx_rec_done(ctx);
+			if (err > 0) {
+				consume_skb(darg.skb);
+				continue;
+			}
 			skb = darg.skb;
 		}
 
@@ -2175,6 +2270,11 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
 			err = tls_rx_one_record(sk, NULL, &darg);
 			if (err < 0)
 				goto read_sock_end;
+			if (err > 0) {
+				tls_rx_rec_done(ctx);
+				consume_skb(darg.skb);
+				continue;
+			}
 
 			released = tls_read_flush_backlog(sk, prot, INT_MAX,
 							  0, decrypted,
@@ -2574,6 +2674,12 @@ static void tls_finish_key_update(struct sock *sk, struct tls_context *tls_ctx)
 {
 	struct tls_sw_context_rx *ctx = tls_ctx->priv_ctx_rx;
 
+	/* Only a pending KeyUpdate holds poll() back. The in-kernel rekey
+	 * runs while the KeyUpdate record is still queued.
+	 */
+	if (!READ_ONCE(ctx->key_update_pending))
+		return;
+
 	WRITE_ONCE(ctx->key_update_pending, false);
 	/* wake-up pre-existing poll() */
 	ctx->saved_data_ready(sk);

-- 
2.55.0

