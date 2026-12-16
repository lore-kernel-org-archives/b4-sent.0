From: Martin Belanger <martin.nvme.dev@gmail.com>
Date: Wed, 16 Dec 2026 08:23:23 -0500
Subject: [PATCH RFC net-next v2 4/4] handshake: perform TLS 1.3 KeyUpdate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-keyupdate-handshake-rfc-v2-4-02e4ea588eca@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427403; l=14678;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=aneaMPx76/M70mLc9hBipkJynM5YAn/OKewG/CFsQfk=;
 b=Uvnz139uAf8/FhbtTuCQhcGAsYmaDEY+nJmvgxVKYgP+GqJ039/Hd2e+jzEL51s7dda4im/f7
 kE0yPZlPneJAPNXHMgY4bmFeNtGpAoEBLcYB6c+/1+Qf6A40BCWXEsx
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Martin Belanger <martin.belanger@dell.com>

When the agent passed the traffic secrets, attach a tls_handshake_ops
handler to the socket. It sends a KeyUpdate when the TX key reaches its
record limit, answers a KeyUpdate with update_requested, ends the
connection if the peer sends more than 8 KeyUpdates per second, and
derives the next keys with HKDF-Expand-Label.

The record limit is 2^24 for AES-GCM (RFC 9846 section 5.5 allows
2^24.5) and 2^23 - 1 for AES-128-CCM. RFC 9846 has no limit for AES-CCM;
RFC 9147 section 4.5.3 allows 2^23 records. ChaCha20-Poly1305 has no
limit. The module parameter keyupdate_records can lower the limit.

The secret length must match the cipher. The SM4 ciphers are not
supported: they need HKDF with SM3.

The module parameter keyupdate_request is for tests only and needs
CONFIG_DEBUG_KERNEL. It sets update_requested in each KeyUpdate sent.

Signed-off-by: Martin Belanger <martin.belanger@dell.com>
---
 Documentation/admin-guide/kernel-parameters.txt |  15 ++
 net/Kconfig                                     |   2 +
 net/handshake/Makefile                          |   2 +-
 net/handshake/handshake.h                       |   2 +
 net/handshake/keyupdate.c                       | 311 ++++++++++++++++++++++++
 net/handshake/tlshd.c                           |  29 ++-
 6 files changed, 359 insertions(+), 2 deletions(-)

diff --git a/Documentation/admin-guide/kernel-parameters.txt b/Documentation/admin-guide/kernel-parameters.txt
index 62868c746143..21a0e43ab5af 100644
--- a/Documentation/admin-guide/kernel-parameters.txt
+++ b/Documentation/admin-guide/kernel-parameters.txt
@@ -1910,6 +1910,21 @@ Kernel parameters
 			Format: <unsigned int> such that (rxsize & ~0x1fffc0) == 0.
 			Default: 1024
 
+	handshake.keyupdate_records=
+			[NET] Send a TLS 1.3 KeyUpdate after this many records
+			per transmit key, on sockets of kernel TLS consumers.
+			A value above the limit of the cipher has no effect:
+			2^24 for AES-GCM, 2^23 - 1 for AES-128-CCM. A change
+			applies to new connections. ChaCha20-Poly1305 has no
+			limit and ignores this parameter.
+			Default: 0 (use the limit of the cipher)
+
+	handshake.keyupdate_request=
+			[NET] Test only, needs CONFIG_DEBUG_KERNEL. Set
+			update_requested in each KeyUpdate sent.
+			Format: <bool>
+			Default: 0
+
 	hardened_usercopy=
 			[KNL] Under CONFIG_HARDENED_USERCOPY, whether
 			hardening is enabled for this boot. Hardened
diff --git a/net/Kconfig b/net/Kconfig
index 102c7daeb9fc..a38ea8891020 100644
--- a/net/Kconfig
+++ b/net/Kconfig
@@ -93,6 +93,8 @@ source "net/xdp/Kconfig"
 config NET_HANDSHAKE
 	bool
 	depends on SUNRPC || NVME_TARGET_TCP || NVME_TCP
+	select CRYPTO_LIB_SHA256
+	select CRYPTO_LIB_SHA512
 	default y
 
 config NET_HANDSHAKE_KUNIT_TEST
diff --git a/net/handshake/Makefile b/net/handshake/Makefile
index ef4d9a2112bd..4ca4d843b329 100644
--- a/net/handshake/Makefile
+++ b/net/handshake/Makefile
@@ -8,6 +8,6 @@
 #
 
 obj-y += handshake.o
-handshake-y := alert.o genl.o netlink.o request.o tlshd.o trace.o
+handshake-y := alert.o genl.o keyupdate.o netlink.o request.o tlshd.o trace.o
 
 obj-$(CONFIG_NET_HANDSHAKE_KUNIT_TEST) += handshake-test.o
diff --git a/net/handshake/handshake.h b/net/handshake/handshake.h
index da61cadd1ad3..cbf24e89c70c 100644
--- a/net/handshake/handshake.h
+++ b/net/handshake/handshake.h
@@ -82,6 +82,8 @@ struct handshake_net *handshake_pernet(struct net *net);
 struct handshake_req *handshake_req_alloc(const struct handshake_proto *proto,
 					  gfp_t flags);
 int handshake_req_hash_init(void);
+int handshake_keyupdate_attach(struct sock *sk, const u8 *tx, const u8 *rx,
+			       unsigned int len);
 void handshake_req_hash_destroy(void);
 void *handshake_req_private(struct handshake_req *req);
 struct handshake_req *handshake_req_hash_lookup(struct sock *sk);
diff --git a/net/handshake/keyupdate.c b/net/handshake/keyupdate.c
new file mode 100644
index 000000000000..7e2f987d030d
--- /dev/null
+++ b/net/handshake/keyupdate.c
@@ -0,0 +1,311 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/* Copyright (c) 2026 Dell Technologies Inc. or its subsidiaries.
+ *
+ * TLS 1.3 KeyUpdate for kTLS sockets whose handshake ran through
+ * net/handshake, RFC 9846 sections 4.7.3, 5.5 and 7.
+ *
+ * The handshake agent passes the application traffic secrets in the
+ * DONE command. This file keeps them and handles KeyUpdate: it parses a
+ * received KeyUpdate, builds the KeyUpdate to send, and derives the
+ * next keys. kTLS decides where in the record stream each step runs.
+ */
+
+#include <crypto/sha2.h>
+#include <linux/jiffies.h>
+#include <linux/moduleparam.h>
+#include <linux/slab.h>
+#include <linux/string.h>
+#include <linux/unaligned.h>
+#include <net/sock.h>
+#include <net/tls.h>
+
+#include "handshake.h"
+
+/* KeyUpdate: msg_type, 24-bit length, request_update */
+#define HS_KU_MSG_SIZE		5
+#define HS_KU_NOT_REQUESTED	0
+#define HS_KU_REQUESTED		1
+
+#define HS_KU_MAX_SECRET	SHA384_DIGEST_SIZE
+
+/* A peer that sends more KeyUpdates than this in one second ends the
+ * connection.
+ */
+#define HS_KU_RX_MAX_PER_SEC	8
+
+/* Section 4.7.3: the epoch must not exceed 2^48-1. The application
+ * traffic secrets start at epoch 3.
+ */
+#define HS_KU_MAX_UPDATES	(BIT_ULL(48) - 4)
+
+/* Section 5.5 allows 2^24.5 full-size records per AES-GCM key */
+#define HS_KU_GCM_RECORDS	BIT_ULL(24)
+
+/* RFC 9846 has no limit for AES-CCM. RFC 9147 section 4.5.3 allows 2^23
+ * records per AEAD_AES_128_CCM key. Keep one for the KeyUpdate.
+ */
+#define HS_KU_CCM_RECORDS	(BIT_ULL(23) - 1)
+
+static unsigned long long keyupdate_records;
+module_param(keyupdate_records, ullong, 0644);
+MODULE_PARM_DESC(keyupdate_records,
+		 "Records per TX key before a KeyUpdate (default 0: limit of the cipher)");
+
+static bool keyupdate_request;
+#ifdef CONFIG_DEBUG_KERNEL
+module_param(keyupdate_request, bool, 0644);
+MODULE_PARM_DESC(keyupdate_request,
+		 "Test only: ask the peer to update in each KeyUpdate sent");
+#endif
+
+struct hs_keyupdate {
+	u8 tx[HS_KU_MAX_SECRET];
+	u8 rx[HS_KU_MAX_SECRET];
+	unsigned int len;
+	u64 tx_updates;
+	bool reply;		/* peer set update_requested */
+	bool request;		/* the last KeyUpdate built sets it */
+	bool asked;		/* we sent it, no answer yet */
+	u8 rx_count;
+	u64 rx_window;		/* jiffies64 */
+};
+
+#define HS_HKDF_LABEL_PREFIX		"tls13 "
+#define HS_HKDF_LABEL_PREFIX_LEN	(sizeof(HS_HKDF_LABEL_PREFIX) - 1)
+#define HS_HKDF_LABEL_MAX		32
+
+/* HKDF-Expand-Label with an empty context, section 7.1. The secret is a
+ * traffic secret of the hash length, and no output is longer than the
+ * hash, so HKDF-Expand is a single HMAC.
+ */
+static int hs_hkdf_expand_label(const u8 *secret, size_t secret_len,
+				const char *label, u8 *out, size_t out_len)
+{
+	u8 info[2 + 1 + HS_HKDF_LABEL_PREFIX_LEN + HS_HKDF_LABEL_MAX + 1 + 1];
+	size_t label_len = strlen(label);
+	u8 tmp[SHA384_DIGEST_SIZE];
+	size_t pos = 0;
+
+	if (secret_len != SHA256_DIGEST_SIZE &&
+	    secret_len != SHA384_DIGEST_SIZE)
+		return -EINVAL;
+	if (!out_len || out_len > secret_len || label_len > HS_HKDF_LABEL_MAX)
+		return -EINVAL;
+
+	put_unaligned_be16(out_len, info);
+	pos += 2;
+	info[pos++] = HS_HKDF_LABEL_PREFIX_LEN + label_len;
+	memcpy(info + pos, HS_HKDF_LABEL_PREFIX, HS_HKDF_LABEL_PREFIX_LEN);
+	pos += HS_HKDF_LABEL_PREFIX_LEN;
+	memcpy(info + pos, label, label_len);
+	pos += label_len;
+	info[pos++] = 0;	/* empty context */
+	info[pos++] = 1;	/* HKDF-Expand counter */
+
+	if (secret_len == SHA256_DIGEST_SIZE)
+		hmac_sha256_usingrawkey(secret, secret_len, info, pos, tmp);
+	else
+		hmac_sha384_usingrawkey(secret, secret_len, info, pos, tmp);
+
+	memcpy(out, tmp, out_len);
+	memzero_explicit(tmp, sizeof(tmp));
+
+	return 0;
+}
+
+static int hs_ku_rx_record(void *priv, const u8 *data, unsigned int len,
+			   unsigned int full_len)
+{
+	struct hs_keyupdate *ku = priv;
+	u64 now = get_jiffies_64();
+	int flags;
+
+	if (!len || data[0] != TLS_HANDSHAKE_KEYUPDATE)
+		return 0;
+
+	/* A KeyUpdate must end its record (section 5.1) */
+	if (full_len != HS_KU_MSG_SIZE || len != HS_KU_MSG_SIZE)
+		return -EBADMSG;
+	if (data[1] || data[2] || data[3] != 1)
+		return -EBADMSG;
+	if (data[4] != HS_KU_NOT_REQUESTED && data[4] != HS_KU_REQUESTED)
+		return -EBADMSG;
+
+	if (!ku->rx_count || time_after64(now, ku->rx_window + HZ)) {
+		ku->rx_window = now;
+		ku->rx_count = 0;
+	}
+	if (++ku->rx_count > HS_KU_RX_MAX_PER_SEC) {
+		net_warn_ratelimited("handshake: peer sent more than %d KeyUpdates in one second\n",
+				     HS_KU_RX_MAX_PER_SEC);
+		return -EBADMSG;
+	}
+
+	/* Any KeyUpdate from the peer answers our update_requested */
+	ku->asked = false;
+
+	flags = TLS_HS_CONSUMED | TLS_HS_RX_REKEY;
+	if (data[4] == HS_KU_REQUESTED) {
+		ku->reply = true;
+		flags |= TLS_HS_TX_PENDING;
+	}
+	pr_debug("handshake: KeyUpdate received, update_requested=%u\n",
+		 data[4]);
+
+	return flags;
+}
+
+static int hs_ku_tx_record(void *priv, u8 *buf, unsigned int size,
+			   bool limit)
+{
+	struct hs_keyupdate *ku = priv;
+
+	if (ku->tx_updates >= HS_KU_MAX_UPDATES) {
+		/* Ignore update_requested. At the limit the connection
+		 * must end.
+		 */
+		ku->reply = false;
+		return limit ? -EKEYEXPIRED : 0;
+	}
+	if (size < HS_KU_MSG_SIZE)
+		return -EINVAL;
+
+	/* A reply must carry update_not_requested */
+	ku->request = !ku->reply && !ku->asked &&
+		      READ_ONCE(keyupdate_request);
+
+	buf[0] = TLS_HANDSHAKE_KEYUPDATE;
+	buf[1] = 0;
+	buf[2] = 0;
+	buf[3] = 1;
+	buf[4] = ku->request ? HS_KU_REQUESTED : HS_KU_NOT_REQUESTED;
+
+	return HS_KU_MSG_SIZE;
+}
+
+static int hs_ku_next_key(void *priv, bool tx, u8 *key, unsigned int key_len,
+			  u8 *iv, unsigned int iv_len)
+{
+	struct hs_keyupdate *ku = priv;
+	u8 *secret = tx ? ku->tx : ku->rx;
+	u8 next[HS_KU_MAX_SECRET] = {};
+	int rc;
+
+	rc = hs_hkdf_expand_label(secret, ku->len, "traffic upd", next,
+				  ku->len);
+	if (!rc)
+		rc = hs_hkdf_expand_label(next, ku->len, "key", key, key_len);
+	if (!rc)
+		rc = hs_hkdf_expand_label(next, ku->len, "iv", iv, iv_len);
+	if (!rc) {
+		memcpy(secret, next, ku->len);
+		if (tx) {
+			/* kTLS sent the KeyUpdate */
+			pr_debug("handshake: KeyUpdate sent, update_requested=%d reply=%d\n",
+				 ku->request, ku->reply);
+			ku->tx_updates++;
+			ku->reply = false;
+			if (ku->request)
+				ku->asked = true;
+		}
+	}
+
+	memzero_explicit(next, sizeof(next));
+
+	return rc;
+}
+
+static void hs_ku_release(void *priv)
+{
+	kfree_sensitive(priv);
+}
+
+static const struct tls_handshake_ops hs_ku_ops = {
+	.rx_record	= hs_ku_rx_record,
+	.tx_record	= hs_ku_tx_record,
+	.next_key	= hs_ku_next_key,
+	.release	= hs_ku_release,
+};
+
+/* Get the secret length and the record limit of a cipher, 0: no limit.
+ * The secret has the length of the hash of the cipher suite.
+ */
+static int hs_ku_cipher_params(u16 cipher_type, unsigned int *secret_len,
+			       u64 *limit)
+{
+	u64 records = READ_ONCE(keyupdate_records);
+
+	switch (cipher_type) {
+	case TLS_CIPHER_AES_GCM_128:
+		*secret_len = SHA256_DIGEST_SIZE;
+		*limit = min_not_zero(records, HS_KU_GCM_RECORDS);
+		return 0;
+	case TLS_CIPHER_AES_GCM_256:
+		*secret_len = SHA384_DIGEST_SIZE;
+		*limit = min_not_zero(records, HS_KU_GCM_RECORDS);
+		return 0;
+	case TLS_CIPHER_AES_CCM_128:
+		*secret_len = SHA256_DIGEST_SIZE;
+		*limit = min_not_zero(records, HS_KU_CCM_RECORDS);
+		return 0;
+	case TLS_CIPHER_CHACHA20_POLY1305:
+		*secret_len = SHA256_DIGEST_SIZE;
+		*limit = 0;
+		return 0;
+	default:
+		/* SM4 uses SM3, which is not supported here */
+		return -EOPNOTSUPP;
+	}
+}
+
+/**
+ * handshake_keyupdate_attach - handle KeyUpdate on a kTLS socket
+ * @sk: socket with both kTLS keys installed
+ * @tx: TX application traffic secret
+ * @rx: RX application traffic secret
+ * @len: length of each secret, must match the cipher of the socket
+ *
+ * Return: 0 on success, or a negative errno. On error the socket works
+ * as before, without KeyUpdate.
+ */
+int handshake_keyupdate_attach(struct sock *sk, const u8 *tx, const u8 *rx,
+			       unsigned int len)
+{
+	unsigned int secret_len;
+	struct tls_context *ctx;
+	struct hs_keyupdate *ku;
+	u64 limit;
+	int rc;
+
+	if (len > HS_KU_MAX_SECRET)
+		return -EINVAL;
+
+	ku = kzalloc_obj(*ku);
+	if (!ku)
+		return -ENOMEM;
+	memcpy(ku->tx, tx, len);
+	memcpy(ku->rx, rx, len);
+	ku->len = len;
+
+	lock_sock(sk);
+	ctx = tls_sw_ctx_tls13(sk);
+	if (!ctx) {
+		rc = -EOPNOTSUPP;
+		goto out;
+	}
+	rc = hs_ku_cipher_params(ctx->prot_info.cipher_type, &secret_len,
+				 &limit);
+	if (rc)
+		goto out;
+	if (len != secret_len) {
+		rc = -EINVAL;
+		goto out;
+	}
+	rc = tls_set_handshake_ops(sk, &hs_ku_ops, ku, limit);
+out:
+	release_sock(sk);
+	if (rc)
+		kfree_sensitive(ku);
+
+	return rc;
+}
diff --git a/net/handshake/tlshd.c b/net/handshake/tlshd.c
index 7567150c2a4f..dcc45731b708 100644
--- a/net/handshake/tlshd.c
+++ b/net/handshake/tlshd.c
@@ -85,6 +85,30 @@ static void tls_handshake_remote_peerids(struct tls_handshake_req *treq,
 	}
 }
 
+/* The handshake agent passed the TLS 1.3 traffic secrets: let
+ * net/handshake perform KeyUpdate. Without them, or on error, the
+ * session works as before.
+ */
+static void tls_handshake_keyupdate(struct sock *sk, struct genl_info *info)
+{
+	struct nlattr *tx = info->attrs[HANDSHAKE_A_DONE_TX_SECRET];
+	struct nlattr *rx = info->attrs[HANDSHAKE_A_DONE_RX_SECRET];
+	int rc;
+
+	if (!tx || !rx)
+		return;
+	if (nla_len(tx) != nla_len(rx)) {
+		pr_warn_ratelimited("handshake: TX and RX secret lengths differ\n");
+		return;
+	}
+
+	rc = handshake_keyupdate_attach(sk, nla_data(tx), nla_data(rx),
+					nla_len(tx));
+	if (rc)
+		pr_warn_ratelimited("handshake: KeyUpdate not available (%d)\n",
+				    rc);
+}
+
 /**
  * tls_handshake_done - callback to handle a CMD_DONE request
  * @req: socket on which the handshake was performed
@@ -101,8 +125,11 @@ static void tls_handshake_done(struct handshake_req *req,
 	if (info)
 		tls_handshake_remote_peerids(treq, info);
 
-	if (!status)
+	if (!status) {
 		set_bit(HANDSHAKE_F_REQ_SESSION, &req->hr_flags);
+		if (info)
+			tls_handshake_keyupdate(req->hr_sk, info);
+	}
 
 	treq->th_consumer_done(treq->th_consumer_data, status,
 			       treq->th_peerid[0]);

-- 
2.55.0

