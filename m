From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 11:47:29 +0300
Subject: [PATCH RESEND 1/2] insert-sys-cert: compare certificates with
 memcmp()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-insert-sys-cert-fixes-v1-1-3b2a340ace84@gmail.com>
References: <20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com>
In-Reply-To: <20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com>
To: jarkko@kernel.org, zohar@linux.ibm.com, dhowells@redhat.com
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798879648; l=1449;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=FgRBcflnXTuATG4kcw6zH10EUkg7zgCyqP68qQVH59s=;
 b=BusGBUJLquZm807vV4Nxwt2K5uD490wMmTH0nvDccX3znTzm3z/JGyLIrM/SNcS/IN08IcIR6
 YLm0QchYb19D6fnv7KCxOD8Jeru9l6opwOWHoLh9EDVt4Y/LB1lzlJb
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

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
Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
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

