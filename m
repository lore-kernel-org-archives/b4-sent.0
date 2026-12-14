From: Elle Rhumsaa <elle@weathered-steel.dev>
Date: Mon, 14 Dec 2026 04:38:53 +0000
Subject: [PATCH] rsa: define OPENSSL_ENGINE_STUBS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-openssl-engine-stubs-v1-1-9592484ebf1d@weathered-steel.dev>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJLYLGqxgXbf2BMWYgHTAmh
 Ltbdfkt3tvIkAVGl2qjjJeYTFrgDhWlMegAlnsx+dp3zrsjTzPU7MnQQRRsyxqNTynG9ty6JjS
 BSjpn9PL+ba+3v22ND6Tl+6J9/wAWMcA4eAAAAA==
X-Change-ID: 20261214-openssl-engine-stubs-7cbb58513a3a
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Elle Rhumsaa <elle@weathered-steel.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797223133; l=699;
 i=elle@weathered-steel.dev; s=20261214; h=from:subject:message-id;
 bh=ZjEYpR1ksRxXK54cBDPXobahGRecYNeJVvduxxfBceU=;
 b=H33FNDlLf+01Vz1WyqwwXNneH/XHmyF5iAU7foxVmoj7YuLenF6oCJf9UP7F3d30I0ZrNO6//
 2Zndv5Hb/9rCPPjFypwpxwxAlB2/De9dTuuGBVoHCUIeTGliWCY60hj
X-Developer-Key: i=elle@weathered-steel.dev; a=ed25519;
 pk=IJKRHL0s2oFGD0zRkhBfjbnumqF801gpfYG0vlkxGOc=
X-Endpoint-Received: by B4 Relay for elle@weathered-steel.dev/20261214 with auth_id=1870
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Defines the `OPENSSL_ENGINE_STUBS` macro to provide stubs for the
deprecated OpenSSL Engine APIs.

Signed-off-by: Elle Rhumsaa <elle@weathered-steel.dev>
---
 lib/rsa/rsa-sign.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/lib/rsa/rsa-sign.c b/lib/rsa/rsa-sign.c
index 0e38c9e802f..a17b82765c2 100644
--- a/lib/rsa/rsa-sign.c
+++ b/lib/rsa/rsa-sign.c
@@ -4,6 +4,7 @@
  */
 
 #define OPENSSL_API_COMPAT 0x10101000L
+#define OPENSSL_ENGINE_STUBS 1
 
 #include "mkimage.h"
 #include <stdlib.h>

---
base-commit: 496cb67596cf83a0c75a9ccf138c6fb4069c730f
change-id: 20261214-openssl-engine-stubs-7cbb58513a3a

Best regards,
--  
Elle Rhumsaa <elle@weathered-steel.dev>

