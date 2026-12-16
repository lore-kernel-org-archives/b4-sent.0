From: Martin Belanger <martin.nvme.dev@gmail.com>
Date: Wed, 16 Dec 2026 08:23:21 -0500
Subject: [PATCH RFC net-next v2 2/4] tls: let an in-kernel handler process
 post-handshake messages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-keyupdate-handshake-rfc-v2-2-02e4ea588eca@gmail.com>
References: <20261216-keyupdate-handshake-rfc-v2-0-02e4ea588eca@gmail.com>
In-Reply-To: <20261216-keyupdate-handshake-rfc-v2-0-02e4ea588eca@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427403; l=18839;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=PcHGc3YloaGVyEvIuyKHRmXJQY+6kgJc0oHLpAikNpU=;
 b=yW4F85x8Ig4+WWSMRzrF6NauhUALW9ia89wvsEUe1wlbdToElStSAHwX+e/Q5GjIDJCMyDOkx
 YipggmigqA9AM3O2uPxemNzJPSdpFcvEsRt+CFsjnLIn6ZOFrc2Unzd
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Martin Belanger <martin.belanger@dell.com>

After a handshake through net/handshake, a kernel consumer owns the
socket. A KeyUpdate from the peer then stops the connection: no user
space reads the record or installs the next key.

Add struct tls_handshake_ops. A handler attached with
tls_set_handshake_ops() gets each received handshake record, provides
the KeyUpdate to send, and derives the next keys. kTLS sends the
record and installs the keys at the correct place in the record stream,
under its own locks. A record the handler consumes does not reach the
reader. It counts toward the limit for empty records, so that a peer
cannot keep the reader in the kernel. The handler can set a record limit
for the TX key; kTLS asks for a record to send before the first record
over the limit.

Only TLS 1.3 sockets with software crypto in both directions accept a
handler. It stays attached until the socket is closed. Meanwhile TLS_TX
and TLS_RX fail with -EBUSY: a key set from user space would not match
the secrets of the handler, and sending a KeyUpdate can release the
socket lock. Sockets without a handler are not affected.

RFC 9846 section 5.1 does not allow zero-length handshake records. End
the connection on such a record when a handler is attached.

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
 include/net/tls.h  |  94 +++++++++++++++++++
 net/tls/tls_main.c |  11 ++-
 net/tls/tls_sw.c   | 268 +++++++++++++++++++++++++++++++++++++++++++++++++++--
 3 files changed, 361 insertions(+), 12 deletions(-)

diff --git a/include/net/tls.h b/include/net/tls.h
index 0b001b8ab1c3..2225fc4e2c80 100644
--- a/include/net/tls.h
+++ b/include/net/tls.h
@@ -101,6 +101,8 @@ struct tls_sw_context_tx {
 	struct list_head tx_list;
 	atomic_t encrypt_pending;
 	u8 async_capable:1;
+	bool hs_pending;  /* send a handshake record before the next data */
+	u64 hs_rec_limit; /* records per key, 0: no limit */
 
 #define BIT_TX_SCHEDULED	0
 #define BIT_TX_CLOSING		1
@@ -225,6 +227,38 @@ struct tls_prot_info {
 	u16 tail_size;
 };
 
+/* Return flags of tls_handshake_ops.rx_record() */
+#define TLS_HS_CONSUMED		BIT(0)	/* do not pass the record up */
+#define TLS_HS_RX_REKEY		BIT(1)	/* install the next RX key now */
+#define TLS_HS_TX_PENDING	BIT(2)	/* send a record before the next data */
+
+/* Longest handshake record a handler sees or sends */
+#define TLS_HS_RECORD_MAX	16
+
+/**
+ * struct tls_handshake_ops - in-kernel handler of post-handshake messages
+ * @rx_record: a received handshake record. @data holds the first @len
+ *	bytes of the @full_len byte record. Return TLS_HS_* flags, or a
+ *	negative errno to end the connection.
+ * @tx_record: write the KeyUpdate message to send into @buf. @limit is
+ *	true when the TX key reached its record limit. Return its length,
+ *	0 if there is nothing to send, or a negative errno. kTLS sends it
+ *	with the current key, then installs the next TX key.
+ * @next_key: derive the next key and IV of one direction. kTLS installs
+ *	them with sequence number 0.
+ * @release: free @priv, when the socket is closed.
+ *
+ * All calls are made with the socket locked and must not sleep.
+ */
+struct tls_handshake_ops {
+	int (*rx_record)(void *priv, const u8 *data, unsigned int len,
+			 unsigned int full_len);
+	int (*tx_record)(void *priv, u8 *buf, unsigned int size, bool limit);
+	int (*next_key)(void *priv, bool tx, u8 *key, unsigned int key_len,
+			u8 *iv, unsigned int iv_len);
+	void (*release)(void *priv);
+};
+
 struct tls_context {
 	/* read-only cache line */
 	struct tls_prot_info prot_info;
@@ -267,6 +301,10 @@ struct tls_context {
 	union tls_crypto_context crypto_send;
 	union tls_crypto_context crypto_recv;
 
+	/* In-kernel handshake handler, protected by the socket lock */
+	const struct tls_handshake_ops *hs_ops;
+	void *hs_priv;
+
 	struct list_head list;
 	refcount_t refcount;
 	struct rcu_head rcu;
@@ -425,6 +463,62 @@ static inline bool tls_sw_has_ctx_rx(const struct sock *sk)
 	return !!tls_sw_ctx_rx(ctx);
 }
 
+/* The TLS context of a kTLS socket that uses TLS 1.3 in software in
+ * both directions, or NULL. Called with the socket locked.
+ */
+static inline struct tls_context *tls_sw_ctx_tls13(struct sock *sk)
+{
+	const struct inet_connection_sock *icsk;
+	struct tls_context *ctx;
+
+	if (!sk_is_inet(sk) || !inet_test_bit(IS_ICSK, sk))
+		return NULL;
+	icsk = inet_csk(sk);
+	if (!icsk->icsk_ulp_ops || strcmp(icsk->icsk_ulp_ops->name, "tls"))
+		return NULL;
+	ctx = tls_get_ctx(sk);
+	if (!ctx || ctx->tx_conf != TLS_SW || ctx->rx_conf != TLS_SW ||
+	    ctx->prot_info.version != TLS_1_3_VERSION)
+		return NULL;
+
+	return ctx;
+}
+
+/**
+ * tls_set_handshake_ops - attach an in-kernel handshake handler
+ * @sk: kTLS socket, locked, with both keys installed
+ * @ops: the handler
+ * @priv: passed to @ops; released with @ops->release
+ * @tx_rec_limit: records per TX key before tx_record() is called with
+ *	@limit set, or 0 for no limit
+ *
+ * The handler stays attached until the socket is closed. Meanwhile
+ * TLS_TX and TLS_RX fail with -EBUSY.
+ *
+ * Return: 0 on success, -EOPNOTSUPP for a socket that is not TLS 1.3
+ * in software, -EBUSY if a handler is already attached.
+ */
+static inline int tls_set_handshake_ops(struct sock *sk,
+					const struct tls_handshake_ops *ops,
+					void *priv, u64 tx_rec_limit)
+{
+	struct tls_context *ctx = tls_sw_ctx_tls13(sk);
+	struct tls_sw_context_tx *tx_ctx;
+
+	if (!ctx)
+		return -EOPNOTSUPP;
+	if (ctx->hs_ops)
+		return -EBUSY;
+
+	tx_ctx = tls_sw_ctx_tx(ctx);
+	tx_ctx->hs_rec_limit = tx_rec_limit;
+	tx_ctx->hs_pending = false;
+	ctx->hs_priv = priv;
+	ctx->hs_ops = ops;
+
+	return 0;
+}
+
 static inline struct tls_offload_context_rx *
 tls_offload_ctx_rx(const struct tls_context *tls_ctx)
 {
diff --git a/net/tls/tls_main.c b/net/tls/tls_main.c
index 7b117caf7602..8938ccf57384 100644
--- a/net/tls/tls_main.c
+++ b/net/tls/tls_main.c
@@ -356,6 +356,12 @@ static void tls_sk_proto_cleanup(struct sock *sk,
 		tls_device_offload_cleanup_rx(sk);
 		TLS_DEC_STATS(sock_net(sk), LINUX_MIB_TLSCURRRXDEVICE);
 	}
+
+	if (ctx->hs_ops) {
+		ctx->hs_ops->release(ctx->hs_priv);
+		ctx->hs_ops = NULL;
+		ctx->hs_priv = NULL;
+	}
 }
 
 static void tls_sk_proto_close(struct sock *sk, long timeout)
@@ -715,9 +721,10 @@ static int do_tls_setsockopt_conf(struct sock *sk, sockptr_t optval,
 
 	if (TLS_CRYPTO_INFO_READY(crypto_info)) {
 		/* Currently we only support setting crypto info more
-		 * than one time for TLS 1.3
+		 * than one time for TLS 1.3. An in-kernel handshake
+		 * handler owns the keys of its socket.
 		 */
-		if (crypto_info->version != TLS_1_3_VERSION) {
+		if (crypto_info->version != TLS_1_3_VERSION || ctx->hs_ops) {
 			TLS_INC_STATS(sock_net(sk), tx ? LINUX_MIB_TLSTXREKEYERROR
 						       : LINUX_MIB_TLSRXREKEYERROR);
 			return -EBUSY;
diff --git a/net/tls/tls_sw.c b/net/tls/tls_sw.c
index bb384409b631..54e7f70575e3 100644
--- a/net/tls/tls_sw.c
+++ b/net/tls/tls_sw.c
@@ -40,6 +40,7 @@
 #include <linux/module.h>
 #include <linux/kernel.h>
 #include <linux/splice.h>
+#include <linux/unaligned.h>
 #include <crypto/aead.h>
 
 #include <net/strparser.h>
@@ -785,6 +786,8 @@ static int tls_sw_sendmsg_splice(struct sock *sk, struct msghdr *msg,
 	return 0;
 }
 
+static int tls_tx_maybe_update_key(struct sock *sk, int flags);
+
 static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 				 size_t size)
 {
@@ -827,6 +830,21 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 			goto send_end;
 		}
 
+		/* Send a due KeyUpdate before the next data record. Check
+		 * at every record boundary, because one call can write many
+		 * records. A boundary is no open record, or an open record
+		 * without data: a send that fails before it copies data
+		 * leaves such a record. The KeyUpdate itself is sent
+		 * through this function as a handshake record: do not check
+		 * for it.
+		 */
+		if ((!ctx->open_rec || !ctx->open_rec->msg_plaintext.sg.size) &&
+		    record_type == TLS_RECORD_TYPE_DATA) {
+			ret = tls_tx_maybe_update_key(sk, msg->msg_flags);
+			if (ret)
+				goto send_end;
+		}
+
 		if (ctx->open_rec)
 			rec = ctx->open_rec;
 		else
@@ -1027,6 +1045,150 @@ static int tls_sw_sendmsg_locked(struct sock *sk, struct msghdr *msg,
 	return copied > 0 ? copied : ret;
 }
 
+/* Install the next key of one direction, from the handshake handler.
+ * The record sequence number restarts at zero.
+ */
+static int tls_hs_rekey(struct sock *sk, bool tx)
+{
+	struct tls_context *ctx = tls_get_ctx(sk);
+	const struct tls_cipher_desc *cipher_desc;
+	u8 iv[TLS_MAX_SALT_SIZE + TLS_MAX_IV_SIZE];
+	union tls_crypto_context tmp;
+	struct tls_crypto_info *info = (void *)&tmp;
+	int rc;
+
+	cipher_desc = get_cipher_desc(ctx->prot_info.cipher_type);
+	if (!cipher_desc || cipher_desc->salt + cipher_desc->iv > sizeof(iv))
+		return -EINVAL;
+
+	/* version and cipher_type; the rest of tmp stays zero */
+	memset(&tmp, 0, sizeof(tmp));
+	*info = tx ? ctx->crypto_send.info : ctx->crypto_recv.info;
+
+	rc = ctx->hs_ops->next_key(ctx->hs_priv, tx,
+				   crypto_info_key(info, cipher_desc),
+				   cipher_desc->key, iv,
+				   cipher_desc->salt + cipher_desc->iv);
+	if (rc)
+		goto out;
+
+	memcpy(crypto_info_salt(info, cipher_desc), iv, cipher_desc->salt);
+	memcpy(crypto_info_iv(info, cipher_desc), iv + cipher_desc->salt,
+	       cipher_desc->iv);
+
+	rc = tls_install_crypto_info(sk, tx, info);
+
+out:
+	memzero_explicit(iv, sizeof(iv));
+	memzero_explicit(&tmp, sizeof(tmp));
+
+	return rc;
+}
+
+/* Send the handler's KeyUpdate with the current key, then install the
+ * next TX key. Called with tx_lock held and the socket locked.
+ */
+static int tls_tx_key_update(struct sock *sk, bool limit, int flags)
+{
+	struct tls_context *tls_ctx = tls_get_ctx(sk);
+	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
+	u8 record_type = TLS_RECORD_TYPE_HANDSHAKE;
+	u8 body[TLS_HS_RECORD_MAX];
+	union {
+		struct cmsghdr cmsg;
+		u8 buf[CMSG_SPACE(sizeof(record_type))];
+	} ctrl = {};
+	struct msghdr msg = {};
+	struct cmsghdr *cmsg;
+	struct kvec iov;
+	bool pending;
+	int len, ret;
+
+	len = tls_ctx->hs_ops->tx_record(tls_ctx->hs_priv, body, sizeof(body),
+					 limit);
+	if (!len) {
+		ctx->hs_pending = false;
+		return 0;
+	}
+	if (len < 0 || len > sizeof(body)) {
+		ret = len < 0 ? len : -EINVAL;
+		goto abort;
+	}
+
+	msg.msg_control = &ctrl;
+	msg.msg_controllen = sizeof(ctrl);
+	msg.msg_flags = flags & (MSG_DONTWAIT | MSG_NOSIGNAL);
+
+	cmsg = CMSG_FIRSTHDR(&msg);
+	cmsg->cmsg_level = SOL_TLS;
+	cmsg->cmsg_type = TLS_SET_RECORD_TYPE;
+	cmsg->cmsg_len = CMSG_LEN(sizeof(record_type));
+	memcpy(CMSG_DATA(cmsg), &record_type, sizeof(record_type));
+
+	iov.iov_base = body;
+	iov.iov_len = len;
+	iov_iter_kvec(&msg.msg_iter, ITER_SOURCE, &iov, 1, len);
+
+	/* The send can sleep and release the socket lock. Clear the flag
+	 * before, to keep a request that arrives in the meantime.
+	 */
+	pending = ctx->hs_pending;
+	ctx->hs_pending = false;
+
+	/* A control record closes the open record first, so all data
+	 * written so far goes out with the current key, ahead of it.
+	 */
+	ret = tls_sw_sendmsg_locked(sk, &msg, len);
+	if (ret < 0) {
+		/* Not encrypted: try again before the next data record */
+		ctx->hs_pending |= pending;
+		return ret;
+	}
+	/* The length counts the bytes taken from @msg. It does not tell
+	 * that the record was encrypted, or that TCP accepted it.
+	 */
+	if (ret != len || ctx->open_rec || sk->sk_err ||
+	    sk->sk_shutdown & SEND_SHUTDOWN) {
+		ret = sk->sk_err ? -sk->sk_err : -EPIPE;
+		goto abort;
+	}
+
+	/* Nothing may be encrypted with the next key before this record
+	 * is encrypted with the current one.
+	 */
+	ret = tls_encrypt_async_wait(ctx);
+	if (!ret)
+		ret = tls_hs_rekey(sk, true);
+	if (ret)
+		goto abort;
+
+	return 0;
+
+abort:
+	TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSTXREKEYERROR);
+	tls_err_abort(sk, ret);
+
+	return ret;
+}
+
+/* Before a new data record: send the handler's record if one is pending
+ * or the TX key reached the handler's record limit.
+ */
+static int tls_tx_maybe_update_key(struct sock *sk, int flags)
+{
+	struct tls_context *tls_ctx = tls_get_ctx(sk);
+	struct tls_sw_context_tx *ctx = tls_sw_ctx_tx(tls_ctx);
+	bool limit;
+
+	/* Both fields stay zero without a handler */
+	limit = ctx->hs_rec_limit &&
+		get_unaligned_be64(tls_ctx->tx.rec_seq) >= ctx->hs_rec_limit;
+	if (likely(!limit && !ctx->hs_pending))
+		return 0;
+
+	return tls_tx_key_update(sk, limit, flags);
+}
+
 int tls_sw_sendmsg(struct sock *sk, struct msghdr *msg, size_t size)
 {
 	struct tls_context *tls_ctx = tls_get_ctx(sk);
@@ -1551,6 +1713,40 @@ tls_decrypt_device(struct sock *sk, struct msghdr *msg,
 	return 1;
 }
 
+/* Pass a received handshake record to the handshake handler. Return 1
+ * if the handler consumed it, 0 to pass it to the user, or a negative
+ * errno.
+ */
+static int tls_rx_handshake(struct sock *sk, struct tls_context *ctx,
+			    struct sk_buff *skb)
+{
+	const struct strp_msg *rxm = strp_msg(skb);
+	u8 data[TLS_HS_RECORD_MAX];
+	unsigned int len = min_t(unsigned int, rxm->full_len, sizeof(data));
+	int rc;
+
+	if (skb_copy_bits(skb, rxm->offset, data, len))
+		return -EBADMSG;
+
+	rc = ctx->hs_ops->rx_record(ctx->hs_priv, data, len, rxm->full_len);
+	memzero_explicit(data, sizeof(data));
+	if (rc < 0)
+		return rc;
+
+	if (rc & TLS_HS_RX_REKEY) {
+		int err = tls_hs_rekey(sk, false);
+
+		if (err) {
+			TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSRXREKEYERROR);
+			return err;
+		}
+	}
+	if (rc & TLS_HS_TX_PENDING)
+		tls_sw_ctx_tx(ctx)->hs_pending = true;
+
+	return rc & TLS_HS_CONSUMED ? 1 : 0;
+}
+
 static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 				   struct sk_buff *skb)
 {
@@ -1562,8 +1758,13 @@ static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 	if (likely(tlm->control != TLS_RECORD_TYPE_HANDSHAKE))
 		return 0;
 
-	if (rxm->full_len < 1)
-		return 0;
+	if (rxm->full_len < 1) {
+		if (!ctx->hs_ops)
+			return 0;
+		/* RFC 9846 section 5.1 does not allow such a record */
+		err = -EBADMSG;
+		goto abort;
+	}
 
 	err = skb_copy_bits(skb, rxm->offset, &hs_type, 1);
 	if (err < 0) {
@@ -1571,18 +1772,36 @@ static int tls_check_pending_rekey(struct sock *sk, struct tls_context *ctx,
 		return err;
 	}
 
+	if (hs_type == TLS_HANDSHAKE_KEYUPDATE)
+		TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSRXREKEYRECEIVED);
+
+	if (ctx->hs_ops) {
+		err = tls_rx_handshake(sk, ctx, skb);
+		if (err < 0)
+			goto abort;
+		if (err)
+			return 1;
+	}
+
 	if (hs_type == TLS_HANDSHAKE_KEYUPDATE) {
 		struct tls_sw_context_rx *rx_ctx = ctx->priv_ctx_rx;
 
 		WRITE_ONCE(rx_ctx->key_update_pending, true);
-		TLS_INC_STATS(sock_net(sk), LINUX_MIB_TLSRXREKEYRECEIVED);
 	}
 
 	return 0;
+
+abort:
+	tls_err_abort(sk, err);
+	/* callers free the record only on success */
+	consume_skb(skb);
+
+	return err;
 }
 
 /* On decrypt failure the connection is aborted (sk_err set) before
- * returning a negative errno.
+ * returning a negative errno. Return 1 for a record the kernel consumed
+ * (a KeyUpdate): the caller frees it and does not pass it to the user.
  */
 static int tls_rx_one_record(struct sock *sk, struct msghdr *msg,
 			     struct tls_decrypt_arg *darg)
@@ -1591,6 +1810,7 @@ static int tls_rx_one_record(struct sock *sk, struct msghdr *msg,
 	struct tls_sw_context_rx *ctx = tls_sw_ctx_rx(tls_ctx);
 	struct tls_prot_info *prot = &tls_ctx->prot_info;
 	struct strp_msg *rxm;
+	bool empty;
 	int err;
 
 	err = tls_decrypt_device(sk, msg, tls_ctx, darg);
@@ -1606,20 +1826,27 @@ static int tls_rx_one_record(struct sock *sk, struct msghdr *msg,
 	rxm->full_len -= prot->overhead_size;
 	tls_advance_record_sn(sk, prot, &tls_ctx->rx);
 
+	empty = !rxm->full_len &&
+		tls_msg(darg->skb)->control == TLS_RECORD_TYPE_DATA;
+
+	err = tls_check_pending_rekey(sk, tls_ctx, darg->skb);
+	if (err < 0)
+		return err;
+
 	/* A peer may send empty data records, e.g. as cover traffic, but
 	 * a burst of them traps the reader in the kernel. Treat more than
 	 * 128 in a row, without the reader sleeping or returning to the
-	 * caller in between, as a protocol violation. Stop the strparser
-	 * before the next record gets parsed, so the reader finds the
-	 * error in tls_rx_rec_wait().
+	 * caller in between, as a protocol violation. A record consumed
+	 * by the handshake handler counts too. Stop the strparser before
+	 * the next record gets parsed, so the reader finds the error in
+	 * tls_rx_rec_wait().
 	 */
-	if (rxm->full_len ||
-	    tls_msg(darg->skb)->control != TLS_RECORD_TYPE_DATA)
+	if (!empty && !err)
 		ctx->empty_run = 0;
 	else if (unlikely(++ctx->empty_run > 128))
 		tls_strp_abort_strp(&ctx->strp, -EBADMSG);
 
-	return tls_check_pending_rekey(sk, tls_ctx, darg->skb);
+	return err;
 }
 
 int decrypt_skb(struct sock *sk, struct scatterlist *sgout)
@@ -1923,6 +2150,11 @@ int tls_sw_recvmsg(struct sock *sk,
 		err = tls_rx_one_record(sk, msg, &darg);
 		if (err < 0)
 			goto recv_end;
+		if (err > 0) {
+			tls_rx_rec_done(ctx);
+			consume_skb(darg.skb);
+			continue;
+		}
 
 		async |= darg.async;
 
@@ -2083,6 +2315,11 @@ ssize_t tls_sw_splice_read(struct socket *sock,  loff_t *ppos,
 				goto splice_read_end;
 
 			tls_rx_rec_done(ctx);
+			if (err > 0) {
+				/* consumed by the handshake handler */
+				consume_skb(darg.skb);
+				continue;
+			}
 			skb = darg.skb;
 		}
 
@@ -2172,6 +2409,11 @@ int tls_sw_read_sock(struct sock *sk, read_descriptor_t *desc,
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
@@ -2571,6 +2813,12 @@ static void tls_finish_key_update(struct sock *sk, struct tls_context *tls_ctx)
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

