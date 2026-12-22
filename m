From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:41 +0100
Subject: [meta-python][PATCH 12/12] python3-asyncpg: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-12-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1207;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=3kRLz6moaWQaLjOQzgtYEiLFm+BdfCvSrqqAFtYvweQ=;
 b=dvHA75f+qEm1YQ7li5yilf3AolpNmRWbzmD7ozQMwTogoLaPbny2++3pk2RUmaTwaAwDwZcyb
 hYzbXo6wkN5CkbPqYhcB0uZUwM8QM1i2qn5huf+H3Fg0NcGJz5J5P42
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PostgreSQL driver for asyncio, used by knx-telegram-store.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../recipes-devtools/python/python3-asyncpg_0.32.0.bb  | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb b/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb
new file mode 100644
index 0000000000..178249c882
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb
@@ -0,0 +1,18 @@
+SUMMARY = "Asyncio PostgreSQL driver"
+DESCRIPTION = "asyncpg is a PostgreSQL client library for asyncio. It implements the binary protocol of the server directly."
+HOMEPAGE = "https://github.com/MagicStack/asyncpg"
+LICENSE = "Apache-2.0"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=813b34b25fe7db380a4467c87e5728c9"
+
+SRC_URI[sha256sum] = "45e64e56714d888330b884aad1dfb363d0bf43fb343e3d1a8968525f3bade478"
+
+DEPENDS += "python3-packaging-native"
+
+inherit pypi python_setuptools_build_meta cython
+
+RDEPENDS:${PN} += "\
+    python3-asyncio \
+    python3-json \
+    python3-logging \
+    python3-netclient \
+"

-- 
2.56.1

