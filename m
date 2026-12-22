From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:40 +0100
Subject: [meta-python][PATCH 11/12] python3-pillow: enable WebP support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-11-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1049;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=T7yOLKdhLX7kmvINFZZhvEeKePJ9znHRX5lBcHdYe2A=;
 b=dBKMHh7eXsk2pX5G7Wziw9jbAZ6O3jUgxvE3uR3GHxD05imdfD0y1Trni9b8ZU1F2lLx5ZCm2
 Q7v6MNHl/rhD8LySqlwjPo0v8rvFxjEY3mYUM//8XXB4ePsSzBXMvi3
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

