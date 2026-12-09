From: John Vrachnis <john.al.vra@gmail.com>
Date: Wed, 09 Dec 2026 21:48:04 +0200
Subject: [PATCH RFC 2/2] crypto: asymmetric_keys/x509 - Test the obsolete
 authorityKeyIdentifier
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-x509-obsolete-akid-v1-2-508e015502b6@gmail.com>
References: <20261209-x509-obsolete-akid-v1-0-508e015502b6@gmail.com>
In-Reply-To: <20261209-x509-obsolete-akid-v1-0-508e015502b6@gmail.com>
To: David Howells <dhowells@redhat.com>, Lukas Wunner <lukas@wunner.de>, 
 Ignat Korchagin <ignat@linux.win>, Herbert Xu <herbert@gondor.apana.org.au>, 
 "David S. Miller" <davem@davemloft.net>
Cc: keyrings@vger.kernel.org, linux-crypto@vger.kernel.org, 
 linux-kernel@vger.kernel.org, John Vrachnis <john.al.vra@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796845683; l=8180;
 i=john.al.vra@gmail.com; s=20261124; h=from:subject:message-id;
 bh=pQ8JjW8grE20UgbrCTPs8BTA4HYo3K/tdAuRJQ/xdKk=;
 b=ZH4+CQ9Se3tRvBVtanCisZ/z8zV5rGxDPAdfDN5Q5nWd2D6qh4ZZw8lnQPmVQjSminmie0Qrl
 15iw3xsD05qDn9T3jh74iDVWMHHm4NoMhZZu7LjBlGt0/IWdihe2GVt
X-Developer-Key: i=john.al.vra@gmail.com; a=ed25519;
 pk=dsOoK9BfFDyY0QBd5ot7lbyvsclTm7pCUIO6KCzcalc=
X-Endpoint-Received: by B4 Relay for john.al.vra@gmail.com/20261124 with auth_id=1629
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add KUnit cases for certificates that name their signer in the obsolete
authorityKeyIdentifier extension (OID 2.5.29.1).  They use the same name
for Subject and Issuer, so without a usable AKID the parser checks the
dummy signature as a self-signature and fails.

Check that the keyIdentifier of a 2.5.29.1 extension, with or without
the certIssuer field, becomes auth_ids[1] and the certificate is not
taken to be self-signed; that a malformed one is ignored; and that a
2.5.29.35 extension takes precedence over it in either order.

This patch was written with the help of an AI coding assistant (Claude
Code with Claude Opus 5.5) and reviewed by me.

Signed-off-by: John Vrachnis <john.al.vra@gmail.com>
---
 crypto/asymmetric_keys/x509_parser_test.c | 149 +++++++++++++++++++++++++++++-
 1 file changed, 144 insertions(+), 5 deletions(-)

diff --git a/crypto/asymmetric_keys/x509_parser_test.c b/crypto/asymmetric_keys/x509_parser_test.c
index c005b6fe6..72c5ec8fb 100644
--- a/crypto/asymmetric_keys/x509_parser_test.c
+++ b/crypto/asymmetric_keys/x509_parser_test.c
@@ -5,7 +5,8 @@
  * The cases build a minimal certificate in memory, vary the Subject or Issuer
  * name, and call x509_cert_parse().  The key and signature are dummies, so
  * Issuer and Subject must differ or the parser tries to verify the signature
- * as a self-signed certificate.
+ * as a self-signed certificate.  The authorityKeyIdentifier cases use the same
+ * name for both, so a failed self-signature check shows up as a parse error.
  */
 #include <kunit/test.h>
 #include <linux/cleanup.h>
@@ -70,17 +71,19 @@ static u8 *put_raw(u8 *out, const u8 *val, size_t len)
 	return out + len;
 }
 
-static struct x509_certificate *parse_cert(struct kunit *test,
-					   const u8 *issuer, size_t issuer_len,
-					   const u8 *subject, size_t subject_len)
+static struct x509_certificate *parse_cert_ext(struct kunit *test,
+					       const u8 *issuer, size_t issuer_len,
+					       const u8 *subject, size_t subject_len,
+					       const u8 *exts, size_t exts_len)
 {
 	/* The parsed certificate keeps pointers into this buffer. */
 	u8 *cert = kunit_kzalloc(test, 256, GFP_KERNEL);
-	u8 tbs[160], body[256], *p = tbs, *q = body;
+	u8 tbs[200], body[256], ext_seq[96], *p = tbs, *q = body;
 
 	KUNIT_ASSERT_NOT_NULL(test, cert);
 	/* Keep tbs[] and body[] large enough for the fixed parts plus the names. */
 	KUNIT_ASSERT_LE(test, issuer_len + subject_len, 64);
+	KUNIT_ASSERT_LE(test, exts_len, 80);
 
 	p = put_raw(p, cert_version, sizeof(cert_version));
 	p = put_raw(p, cert_serial, sizeof(cert_serial));
@@ -89,6 +92,12 @@ static struct x509_certificate *parse_cert(struct kunit *test,
 	p = put_raw(p, cert_validity, sizeof(cert_validity));
 	p = put_raw(p, subject, subject_len);
 	p = put_raw(p, cert_spki, sizeof(cert_spki));
+	if (exts_len) {
+		/* extensions [3] EXPLICIT SEQUENCE OF Extension */
+		u8 *e = put_tlv(ext_seq, 0x30, exts, exts_len);
+
+		p = put_tlv(p, 0xa3, ext_seq, e - ext_seq);
+	}
 
 	q = put_tlv(q, 0x30, tbs, p - tbs);
 	q = put_raw(q, cert_sig_algo, sizeof(cert_sig_algo));
@@ -98,6 +107,14 @@ static struct x509_certificate *parse_cert(struct kunit *test,
 	return x509_cert_parse(cert, p - cert);
 }
 
+static struct x509_certificate *parse_cert(struct kunit *test,
+					   const u8 *issuer, size_t issuer_len,
+					   const u8 *subject, size_t subject_len)
+{
+	return parse_cert_ext(test, issuer, issuer_len, subject, subject_len,
+			      NULL, 0);
+}
+
 /* RFC 5280 allows an empty Subject, so the certificate must parse. */
 static void x509_empty_subject(struct kunit *test)
 {
@@ -141,11 +158,133 @@ static void x509_empty_issuer(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, PTR_ERR_OR_ZERO(cert), -EBADMSG);
 }
 
+/*
+ * Extensions for the authorityKeyIdentifier cases.  The obsolete form
+ * (2.5.29.1) is SEQUENCE { [0] keyIdentifier, [1] Name, [2] serial }.
+ */
+static const u8 kid_old[] = { 0xde, 0xad, 0xbe, 0xef };
+static const u8 kid_new[] = { 0xca, 0xfe, 0xba, 0xbe };
+
+static const u8 ext_old_akid[] = {
+	0x30, 0x1f, 0x06, 0x03, 0x55, 0x1d, 0x01, 0x04, 0x18,
+	0x30, 0x16,
+	0x80, 0x04, 0xde, 0xad, 0xbe, 0xef,
+	0xa1, 0x0e,
+	0x30, 0x0c, 0x31, 0x0a, 0x30, 0x08, 0x06, 0x03, 0x55, 0x04, 0x03,
+	0x0c, 0x01, 0x78
+};
+
+static const u8 ext_old_akid_kid_only[] = {
+	0x30, 0x0f, 0x06, 0x03, 0x55, 0x1d, 0x01, 0x04, 0x08,
+	0x30, 0x06, 0x80, 0x04, 0xde, 0xad, 0xbe, 0xef
+};
+
+/* The SEQUENCE length is one more than its contents. */
+static const u8 ext_old_akid_bad_len[] = {
+	0x30, 0x0f, 0x06, 0x03, 0x55, 0x1d, 0x01, 0x04, 0x08,
+	0x30, 0x07, 0x80, 0x04, 0xde, 0xad, 0xbe, 0xef
+};
+
+static const u8 ext_new_akid[] = {
+	0x30, 0x0f, 0x06, 0x03, 0x55, 0x1d, 0x23, 0x04, 0x08,
+	0x30, 0x06, 0x80, 0x04, 0xca, 0xfe, 0xba, 0xbe
+};
+
+static void expect_auth_id1(struct kunit *test, struct x509_certificate *cert,
+			    const u8 *kid, size_t kid_len)
+{
+	const struct asymmetric_key_id *id;
+
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, cert);
+	id = cert->sig->auth_ids[1];
+	KUNIT_ASSERT_NOT_NULL(test, id);
+	KUNIT_EXPECT_EQ(test, id->len, kid_len);
+	KUNIT_EXPECT_MEMEQ(test, id->data, kid, kid_len);
+	KUNIT_EXPECT_FALSE(test, cert->self_signed);
+}
+
+/*
+ * Control: Subject == Issuer and no AKID, so the dummy signature is checked
+ * against the certificate's own dummy key and the parse fails.
+ */
+static void x509_self_issued_no_akid(struct kunit *test)
+{
+	struct x509_certificate *cert __free(x509_free_certificate) =
+		parse_cert(test, name_cn, sizeof(name_cn),
+			   name_cn, sizeof(name_cn));
+
+	KUNIT_EXPECT_TRUE(test, IS_ERR(cert));
+}
+
+/* An obsolete AKID naming another key: not self-signed, no signature check. */
+static void x509_old_akid(struct kunit *test)
+{
+	struct x509_certificate *cert __free(x509_free_certificate) =
+		parse_cert_ext(test, name_cn, sizeof(name_cn),
+			       name_cn, sizeof(name_cn),
+			       ext_old_akid, sizeof(ext_old_akid));
+
+	expect_auth_id1(test, cert, kid_old, sizeof(kid_old));
+}
+
+static void x509_old_akid_kid_only(struct kunit *test)
+{
+	struct x509_certificate *cert __free(x509_free_certificate) =
+		parse_cert_ext(test, name_cn, sizeof(name_cn),
+			       name_cn, sizeof(name_cn),
+			       ext_old_akid_kid_only,
+			       sizeof(ext_old_akid_kid_only));
+
+	expect_auth_id1(test, cert, kid_old, sizeof(kid_old));
+}
+
+/* A malformed obsolete AKID is ignored, so this fails like the control. */
+static void x509_old_akid_bad_len(struct kunit *test)
+{
+	struct x509_certificate *cert __free(x509_free_certificate) =
+		parse_cert_ext(test, name_cn, sizeof(name_cn),
+			       name_cn, sizeof(name_cn),
+			       ext_old_akid_bad_len,
+			       sizeof(ext_old_akid_bad_len));
+
+	KUNIT_EXPECT_TRUE(test, IS_ERR(cert));
+}
+
+/* With both forms present, 2.5.29.35 wins whichever comes first. */
+static void x509_old_and_new_akid(struct kunit *test)
+{
+	u8 exts[sizeof(ext_old_akid) + sizeof(ext_new_akid)];
+	int i;
+
+	for (i = 0; i < 2; i++) {
+		struct x509_certificate *cert __free(x509_free_certificate) = NULL;
+
+		if (i == 0) {
+			memcpy(exts, ext_old_akid, sizeof(ext_old_akid));
+			memcpy(exts + sizeof(ext_old_akid), ext_new_akid,
+			       sizeof(ext_new_akid));
+		} else {
+			memcpy(exts, ext_new_akid, sizeof(ext_new_akid));
+			memcpy(exts + sizeof(ext_new_akid), ext_old_akid,
+			       sizeof(ext_old_akid));
+		}
+		cert = parse_cert_ext(test, name_cn, sizeof(name_cn),
+				      name_cn, sizeof(name_cn),
+				      exts, sizeof(exts));
+		expect_auth_id1(test, cert, kid_new, sizeof(kid_new));
+	}
+}
+
 static struct kunit_case x509_parser_cases[] = {
 	KUNIT_CASE(x509_empty_subject),
 	KUNIT_CASE(x509_named_subject),
 	KUNIT_CASE(x509_subject_not_a_set),
 	KUNIT_CASE(x509_empty_issuer),
+	KUNIT_CASE(x509_self_issued_no_akid),
+	KUNIT_CASE(x509_old_akid),
+	KUNIT_CASE(x509_old_akid_kid_only),
+	KUNIT_CASE(x509_old_akid_bad_len),
+	KUNIT_CASE(x509_old_and_new_akid),
 	{}
 };
 

-- 
2.56.1

