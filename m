From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:45:24 +0300
Subject: [PATCH v2 2/2] insert-sys-cert: match System.map symbol names
 exactly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-insert-sys-cert-fixes-v2-2-7dde0f044c1e@gmail.com>
References: <20270102-insert-sys-cert-fixes-v2-0-7dde0f044c1e@gmail.com>
In-Reply-To: <20270102-insert-sys-cert-fixes-v2-0-7dde0f044c1e@gmail.com>
To: zohar@linux.ibm.com, dhowells@redhat.com, jarkko@kernel.org
Cc: linux-kernel@vger.kernel.org, keyrings@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890323; l=1459;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=R43g6vaJXG3DFv835JOJpBWLft8EAeKkwGSRsdEjewY=;
 b=TOlqWr0rC8Xb2jl7Kf5NCC2h5C7Qml6qbFJkaIwUy/wrhxEcrAoDcn5CZwe+5B26A8m0/GJmY
 hjhTBJHEDXbCwx0Molt3FFb35n6cX1o/P1VR5qQ/PWDELyhNjEyEjNC
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Emir Faruk Topal <linuxgundem@protonmail.com>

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
Signed-off-by: Emir Faruk Topal <linuxgundem@protonmail.com>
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

