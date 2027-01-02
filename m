From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 11:47:30 +0300
Subject: [PATCH RESEND 2/2] insert-sys-cert: match System.map symbol names
 exactly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-insert-sys-cert-fixes-v1-2-3b2a340ace84@gmail.com>
References: <20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com>
In-Reply-To: <20270102-insert-sys-cert-fixes-v1-0-3b2a340ace84@gmail.com>
To: jarkko@kernel.org, zohar@linux.ibm.com, dhowells@redhat.com
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798879648; l=1458;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=hraQredv7nNRPUWm61rr7eoTt4oyCfZztPipedPg884=;
 b=42C2tXkSWmCjUDyE+WWyPteHE1NRbuZus6fP1+7zuSAzrPYEL1nPDpB6fmvAG1OAx4TrRonuT
 R/DSVEs9uJtCGBIfO3aNm/rPKUP4PDeRMp3SaJKykz4ALSKfYlTx8QG
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the ELF symbol table is missing, get_symbol_from_map() finds a
symbol by searching each System.map line with strstr().  strstr()
matches a substring, so the name "system_extra_cert" also matches the
line for "system_extra_cert_used".

If "system_extra_cert_used" appears first, the certificate symbol is
resolved to that other symbol.  The reserved size is then computed as
zero, and insertion fails with "Certificate is larger than the reserved
area!" even though the certificate fits.

Compare the symbol name at the end of the line instead.  Terminate the
line at the newline, take the text after the last space, and require an
exact match.

Fixes: c4c361059585 ("KEYS: Reserve an extra certificate symbol for inserting without recompiling")
Signed-off-by: Emir Faruk Topal <topalemirfaruk1@gmail.com>
---
 scripts/insert-sys-cert.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/scripts/insert-sys-cert.c b/scripts/insert-sys-cert.c
index 46c8b9b8d8..ebc4ca8f9c 100644
--- a/scripts/insert-sys-cert.c
+++ b/scripts/insert-sys-cert.c
@@ -109,9 +109,11 @@ static void get_symbol_from_map(Elf_Ehdr *hdr, FILE *f, char *name,
 			err("Missing line ending.\n");
 			return;
 		}
-		n = strstr(l, name);
-		if (n)
+		*p = '\0';
+		n = strrchr(l, ' ');
+		if (n && strcmp(n + 1, name) == 0)
 			break;
+		n = NULL;
 	}
 	if (!n) {
 		err("Unable to find symbol: %s\n", name);

-- 
2.47.3

