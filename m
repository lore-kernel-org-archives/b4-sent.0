From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:45:23 +0300
Subject: [PATCH v2 1/2] insert-sys-cert: compare certificates with memcmp()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-insert-sys-cert-fixes-v2-1-7dde0f044c1e@gmail.com>
References: <20270102-insert-sys-cert-fixes-v2-0-7dde0f044c1e@gmail.com>
In-Reply-To: <20270102-insert-sys-cert-fixes-v2-0-7dde0f044c1e@gmail.com>
To: zohar@linux.ibm.com, dhowells@redhat.com, jarkko@kernel.org
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890323; l=1450;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=97JwJHpMvkK8wXFcWPXbRNgL5ius9+48iJazigrFXPU=;
 b=pJag2AASy3yNlcYUYA2U8hISu+aC9G5vIQil11Jdqlop2MBt/is2CBQoLDG2UbmEdGSmuxUPb
 QB09WUvqUv9DChXnpjSfKi+dDt1bLiIWBgAC3GJOtbPU+u8SgZ+LfDU
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Emir Faruk Topal <linuxgundem@protonmail.com>

insert-sys-cert skips the write when the certificate already stored in
vmlinux has the same size and contents as the new file.  The comparison
uses strncmp(), which stops at the first NUL byte.

X.509 certificates are DER encoded and normally contain NUL bytes.  If a
new certificate has the same size as the stored one and the same bytes
up to the first NUL, strncmp() reports a match even when later bytes
differ.  The tool then prints "Certificate was already inserted.",
exits successfully, and leaves vmlinux unchanged.

Compare the certificate bytes with memcmp() instead.  A certificate
that is actually identical is still reported as already inserted.

Fixes: c4c361059585 ("KEYS: Reserve an extra certificate symbol for inserting without recompiling")
Signed-off-by: Emir Faruk Topal <linuxgundem@protonmail.com>
---
 scripts/insert-sys-cert.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/scripts/insert-sys-cert.c b/scripts/insert-sys-cert.c
index 8902836c23..46c8b9b8d8 100644
--- a/scripts/insert-sys-cert.c
+++ b/scripts/insert-sys-cert.c
@@ -387,7 +387,7 @@ int main(int argc, char **argv)
 
 	/* If the existing cert is the same, don't overwrite */
 	if (cert_size == *used &&
-	    strncmp(cert_sym.content, cert, cert_size) == 0) {
+	    memcmp(cert_sym.content, cert, cert_size) == 0) {
 		warn("Certificate was already inserted.\n");
 		exit(EXIT_SUCCESS);
 	}

-- 
2.47.3

