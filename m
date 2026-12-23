From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:12 +0100
Subject: [meta-python][PATCH v2 10/11] python3-pillow: enable WebP support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-10-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=1049;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=T7yOLKdhLX7kmvINFZZhvEeKePJ9znHRX5lBcHdYe2A=;
 b=LZTsPpUguTzHMWKTBLEgANUst1TIbp5+N8BVwpbviALRKr1uGmyj/pRbDzIn+PJJhymRFchrE
 euwfOkIK2hGBrR1Qd3ZIP3NBtyipRFQ9qr3F5BYr4S0UC73bPIFNLRK
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

libwebp is in openembedded-core. Home Assistant uses WebP images, for example
from cameras. The webpmux option does not exist anymore.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 meta-python/recipes-devtools/python/python3-pillow_13.0.0.bb | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-python/recipes-devtools/python/python3-pillow_13.0.0.bb b/meta-python/recipes-devtools/python/python3-pillow_13.0.0.bb
index 148f59509c..9b643618e6 100644
--- a/meta-python/recipes-devtools/python/python3-pillow_13.0.0.bb
+++ b/meta-python/recipes-devtools/python/python3-pillow_13.0.0.bb
@@ -22,8 +22,7 @@ PEP517_BUILD_OPTS += " \
     -C freetype=enable \
     -C lcms=enable \
     -C jpeg2000=enable \
-    -C webp=disable \
-    -C webpmux=disable \
+    -C webp=enable \
     -C imagequant=disable \
 "
 
@@ -33,6 +32,7 @@ DEPENDS += " \
     tiff \
     freetype \
     lcms \
+    libwebp \
     openjpeg \
     python3-pybind11-native \
 "

-- 
2.56.1

