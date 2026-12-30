From: John Vrachnis <john.al.vra@gmail.com>
Date: Wed, 30 Dec 2026 21:36:43 +0200
Subject: [PATCH RFC v2 1/2] crypto: asymmetric_keys/x509 - Use the obsolete
 authorityKeyIdentifier
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-x509-obsolete-akid-v2-1-1e260b99a89f@gmail.com>
References: <20261230-x509-obsolete-akid-v2-0-1e260b99a89f@gmail.com>
In-Reply-To: <20261230-x509-obsolete-akid-v2-0-1e260b99a89f@gmail.com>
To: David Howells <dhowells@redhat.com>, Lukas Wunner <lukas@wunner.de>, 
 Ignat Korchagin <ignat@linux.win>, Herbert Xu <herbert@gondor.apana.org.au>, 
 "David S. Miller" <davem@davemloft.net>
Cc: keyrings@vger.kernel.org, linux-crypto@vger.kernel.org, 
 linux-kernel@vger.kernel.org, John Vrachnis <john.al.vra@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798659402; l=9589;
 i=john.al.vra@gmail.com; s=20261124; h=from:subject:message-id;
 bh=OJETmu+n8XSe6poFnLO/7FpLP43OkIpJkn23E/t3HF4=;
 b=4hQVfo1Y7UDMxtRYbyEos/C6XICA0/7aRuJmP75BRuJUUeehKDQJinnMPKxCiMOgXLbkStQ9x
 ySZNy49Cl/fBOC4Q8xS8/26eU7lZm3s+6YSYRqITCir42LLd17WSo97
X-Developer-Key: i=john.al.vra@gmail.com; a=ed25519;
 pk=dsOoK9BfFDyY0QBd5ot7lbyvsclTm7pCUIO6KCzcalc=
X-Endpoint-Received: by B4 Relay for john.al.vra@gmail.com/20261124 with auth_id=1629
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some firmware ships certificates in the UEFI db that name their signer
only in the obsolete authorityKeyIdentifier extension, OID 2.5.29.1,
from the X.509 v2 drafts, rather than in the RFC 5280 one (2.5.29.35).
Two such certificates on a Gigabyte X670 AORUS ELITE AX (BIOS F42f)
make every boot log:

  integrity: Loading X.509 certificate: UEFI:db
  integrity: Problem loading X.509 certificate -22
  integrity: Error adding keys to platform keyring UEFI:db

Both certificates have Subject == Issuer == "CN=GIGABYTE", no
subjectKeyIdentifier and no 2.5.29.35 extension, and are signed by a
different GIGABYTE key, which the 2.5.29.1 extension identifies:

  2.5.29.1: SEQUENCE {
    [0] keyIdentifier  (16 bytes)
    [1] certIssuer     Name: CN=GIGABYTE
    [2] serialNumber
  }

The parser doesn't know 2.5.29.1, so x509_check_for_self_signed() sees
a self-issued certificate with no AKID, takes it to be self-signed and
verifies its signature against its own key.  That fails with -EINVAL,
and the certificate is rejected.  The same certificate with a 2.5.29.35
AKID naming the same key loads.

Recognise 2.5.29.1.  When there is no 2.5.29.35 extension, the
self-signature is bad and 2.5.29.1 names another key, treat the
certificate as not self-signed and use the keyIdentifier as auth_ids[1],
as if it had come from 2.5.29.35.  certIssuer in the old form is a Name
rather than GeneralNames, so x509_akid_decoder can't parse the
extension; parse it by hand, and ignore it if it is malformed or has no
keyIdentifier, as before.

An extension that names the certificate itself, by its
subjectKeyIdentifier or by its issuer and serial number, is ignored too,
so a damaged self-signed certificate is still rejected.  If a
certificate with a bad self-signature has no subjectKeyIdentifier and
its 2.5.29.1 has only a keyIdentifier, there is nothing to compare it
with, and the certificate is taken to be signed by another key.  The
same already happens with 2.5.29.35.

Looking at 2.5.29.1 only after the self-signature check has failed means
that no certificate that is accepted today is treated differently.
Using it for every certificate that has one would stop some from being
linked to a restricted keyring, because find_asymmetric_key() doesn't
fall back to the Issuer name (auth_ids[2]) once auth_ids[1] is set, and
a signer that has no subjectKeyIdentifier can't be found by key ID.
That includes genuinely self-signed roots with 2.5.29.1 and no
subjectKeyIdentifier.

A certificate accepted this way has not had its signature checked, as
with 2.5.29.35 or when Issuer != Subject.  Keyrings restricted by
signature only accept it if they find the key it names and
verify_signature() succeeds.  restrict_link_by_ca(), used for .machine,
doesn't check signatures, so a CA certificate of this kind that the user
enrolled as a MOK can now be added there, as it can with 2.5.29.35.

This patch was written with the help of an AI coding assistant (Claude
Code), which wrote the code and this description from the root-cause
analysis and test plan I gave it, built and tested it under virtme-ng,
and ran checkpatch and sparse.

Signed-off-by: John Vrachnis <john.al.vra@gmail.com>
---
 crypto/asymmetric_keys/x509_cert_parser.c | 142 +++++++++++++++++++++++++++++-
 include/linux/oid_registry.h              |   1 +
 2 files changed, 140 insertions(+), 3 deletions(-)

diff --git a/crypto/asymmetric_keys/x509_cert_parser.c b/crypto/asymmetric_keys/x509_cert_parser.c
index bfd10f019..b2518a72b 100644
--- a/crypto/asymmetric_keys/x509_cert_parser.c
+++ b/crypto/asymmetric_keys/x509_cert_parser.c
@@ -36,6 +36,8 @@ struct x509_parse_context {
 	const void	*raw_akid;		/* Raw authorityKeyId in ASN.1 */
 	const void	*akid_raw_issuer;	/* Raw directoryName in authorityKeyId */
 	unsigned	akid_raw_issuer_size;
+	const u8	*raw_old_akid;		/* Raw obsolete authorityKeyId */
+	size_t		raw_old_akid_size;
 };
 
 /*
@@ -55,6 +57,126 @@ void x509_free_certificate(struct x509_certificate *cert)
 }
 EXPORT_SYMBOL_GPL(x509_free_certificate);
 
+/* The keyIdentifier in AuthorityKeyIdentifier SEQUENCE is tag(CONT,PRIM,0) */
+#define SEQ_TAG_KEYID (ASN1_CONT << 6)
+
+/*
+ * Read the tag and length of a DER element at @v.  Only the length forms that
+ * fit in a certificate extension are accepted.  Return the header size, or 0
+ * if the element is malformed or runs past @vlen.
+ */
+static size_t x509_old_akid_tl(const u8 *v, size_t vlen, size_t *len)
+{
+	size_t hdr;
+
+	if (vlen < 2)
+		return 0;
+	if (v[1] < 0x80) {
+		hdr = 2;
+		*len = v[1];
+	} else if (v[1] == 0x81 && vlen >= 3 && v[2] >= 0x80) {
+		hdr = 3;
+		*len = v[2];
+	} else if (v[1] == 0x82 && vlen >= 4 && v[2] != 0) {
+		hdr = 4;
+		*len = (v[2] << 8) | v[3];
+	} else {
+		return 0;
+	}
+	if (*len > vlen - hdr)
+		return 0;
+	return hdr;
+}
+
+/*
+ * Take the keyIdentifier from the obsolete authorityKeyIdentifier extension
+ * (OID 2.5.29.1) of the X.509 v2 drafts, which some firmware vendors still
+ * use instead of the RFC 5280 one:
+ *
+ *	SEQUENCE {
+ *		keyIdentifier		[0] IMPLICIT OCTET STRING OPTIONAL,
+ *		certIssuer		[1] Name OPTIONAL,
+ *		certSerialNumber	[2] IMPLICIT INTEGER OPTIONAL
+ *	}
+ *
+ * certIssuer is a Name, not GeneralNames, so x509_akid_decoder can't parse
+ * it.
+ *
+ * Return 1 and set auth_ids[1] to the keyIdentifier if the extension names a
+ * key other than the certificate's own.  Return 0 if it names the certificate
+ * itself, by keyIdentifier or by certIssuer and certSerialNumber, if it is
+ * malformed or if it has no keyIdentifier.
+ */
+static int x509_note_old_akid(struct x509_parse_context *ctx)
+{
+	const struct x509_certificate *cert = ctx->cert;
+	const u8 *v = ctx->raw_old_akid, *kid_data;
+	size_t vlen = ctx->raw_old_akid_size;
+	struct asymmetric_key_id *kid;
+	size_t hdr, len, kid_len, name_len;
+	bool own_issuer = false;
+	int seen;
+
+	if (vlen < 1 || v[0] != (ASN1_CONS_BIT | ASN1_SEQ))
+		return 0;
+	hdr = x509_old_akid_tl(v, vlen, &len);
+	if (!hdr || len != vlen - hdr)
+		return 0;
+	v += hdr;
+	vlen -= hdr;
+
+	/* [0] IMPLICIT OCTET STRING keyIdentifier */
+	if (vlen < 1 || v[0] != SEQ_TAG_KEYID)
+		return 0;
+	hdr = x509_old_akid_tl(v, vlen, &len);
+	if (!hdr || len == 0)
+		return 0;
+	kid_data = v + hdr;
+	kid_len = len;
+	if (kid_len == cert->raw_skid_size &&
+	    !memcmp(kid_data, cert->raw_skid, kid_len))
+		return 0;
+	v += hdr + len;
+	vlen -= hdr + len;
+
+	/* Then optionally [1] certIssuer and [2] certSerialNumber, in order */
+	seen = 0;
+	while (vlen) {
+		if (seen == 0 && v[0] == (ASN1_CONT << 6 | ASN1_CONS_BIT | 1))
+			seen = 1;
+		else if (seen < 2 && v[0] == (ASN1_CONT << 6 | 2))
+			seen = 2;
+		else
+			return 0;
+		hdr = x509_old_akid_tl(v, vlen, &len);
+		if (!hdr)
+			return 0;
+		v += hdr;
+		vlen -= hdr;
+		if (seen == 1) {
+			/* A Name, with nothing after it */
+			hdr = x509_old_akid_tl(v, len, &name_len);
+			if (!hdr || v[0] != (ASN1_CONS_BIT | ASN1_SEQ) ||
+			    name_len != len - hdr)
+				return 0;
+			own_issuer = name_len == cert->raw_issuer_size &&
+				!memcmp(v + hdr, cert->raw_issuer, name_len);
+		} else if (own_issuer && len == cert->raw_serial_size &&
+			   !memcmp(v, cert->raw_serial, len)) {
+			return 0;
+		}
+		v += len;
+		vlen -= len;
+	}
+
+	kid = asymmetric_key_generate_id(kid_data, kid_len, "", 0);
+	if (IS_ERR(kid))
+		return PTR_ERR(kid);
+	pr_debug("obsolete authkeyid %*phN\n", kid->len, kid->data);
+	ctx->cert->sig->auth_ids[1] = kid;
+	return 1;
+}
+
 /*
  * Parse an X.509 certificate
  */
@@ -127,6 +249,16 @@ struct x509_certificate *x509_cert_parse(const void *data, size_t datalen)
 
 	/* Detect self-signed certificates */
 	ret = x509_check_for_self_signed(cert);
+	if ((ret == -EINVAL || ret == -EBADMSG || ret == -EKEYREJECTED) &&
+	    !ctx->raw_akid && ctx->raw_old_akid) {
+		/*
+		 * Self-issued, but not signed by its own key.  If the obsolete
+		 * AKID names another one, the certificate isn't self-signed.
+		 * It is only consulted here, so that it can't change how a
+		 * certificate that is accepted without it finds its signer.
+		 */
+		ret = x509_note_old_akid(ctx) ?: ret;
+	}
 	if (ret < 0)
 		return ERR_PTR(ret);
 
@@ -561,9 +693,6 @@ int x509_extract_key_data(void *context, size_t hdrlen,
 	return 0;
 }
 
-/* The keyIdentifier in AuthorityKeyIdentifier SEQUENCE is tag(CONT,PRIM,0) */
-#define SEQ_TAG_KEYID (ASN1_CONT << 6)
-
 /*
  * Process certificate extensions that are used to qualify the certificate.
  */
@@ -631,6 +760,13 @@ int x509_process_extension(void *context, size_t hdrlen,
 		return 0;
 	}
 
+	if (ctx->last_oid == OID_authorityKeyIdentifierObsolete) {
+		/* Only used if the self-signature check fails */
+		ctx->raw_old_akid = v;
+		ctx->raw_old_akid_size = vlen;
+		return 0;
+	}
+
 	if (ctx->last_oid == OID_basicConstraints) {
 		/*
 		 * Get hold of the basicConstraints
diff --git a/include/linux/oid_registry.h b/include/linux/oid_registry.h
index ebce40285..83b03e51d 100644
--- a/include/linux/oid_registry.h
+++ b/include/linux/oid_registry.h
@@ -91,6 +91,7 @@ enum OID {
 	OID_generationalQualifier,	/* 2.5.4.44 */
 
 	/* Certificate extension IDs */
+	OID_authorityKeyIdentifierObsolete,	/* 2.5.29.1 */
 	OID_subjectKeyIdentifier,	/* 2.5.29.14 */
 	OID_keyUsage,			/* 2.5.29.15 */
 	OID_subjectAltName,		/* 2.5.29.17 */

-- 
2.98.0

