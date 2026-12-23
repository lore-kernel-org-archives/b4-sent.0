From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:13 +0100
Subject: [meta-python][PATCH v2 11/11] python3-asyncpg: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-11-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=2583;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=cEbtG2fjNaQzFjnKhJN8z9EnaMXfvBIYHj+6FsqGdeg=;
 b=1Q1nZh03LvqU4cGDbphOAXWz1Q76BLYe7XCpsob4CAKHPS8RqY6zHUfx09dMqIjPlQpkTxU0B
 Fd42IEjr1GGAd7kHTFDGmdWeUXtB2v+2WNkVD6kyydkIrIDkxx8Tb8O
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PostgreSQL driver for asyncio, used by knx-telegram-store.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../include/ptest-packagelists-meta-python.inc     |  1 +
 .../python/python3-asyncpg/run-ptest               |  4 ++++
 .../python/python3-asyncpg_0.32.0.bb               | 25 ++++++++++++++++++++++
 3 files changed, 30 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 213b16d686..dab27c0c20 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -142,6 +142,7 @@ PTESTS_FAST_META_PYTHON = "\
 
 PTESTS_SLOW_META_PYTHON = "\
     python3-arrow \
+    python3-asyncpg \
     python3-django \
     python3-ecdsa \
     python3-faker \
diff --git a/meta-python/recipes-devtools/python/python3-asyncpg/run-ptest b/meta-python/recipes-devtools/python/python3-asyncpg/run-ptest
new file mode 100755
index 0000000000..a1e5759a0c
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-asyncpg/run-ptest
@@ -0,0 +1,4 @@
+#!/bin/sh
+# The tests start their own PostgreSQL server, which refuses to run as root.
+PGINSTALLATION=$(dirname "$(command -v pg_ctl)")
+su postgres -s /bin/sh -c "PGINSTALLATION=$PGINSTALLATION PYTHONDONTWRITEBYTECODE=1 pytest --automake -p no:cacheprovider tests"
diff --git a/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb b/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb
new file mode 100644
index 0000000000..f5e1e83f85
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-asyncpg_0.32.0.bb
@@ -0,0 +1,25 @@
+SUMMARY = "Asyncio PostgreSQL driver"
+DESCRIPTION = "asyncpg is a PostgreSQL client library for asyncio. It implements the binary protocol of the server directly."
+HOMEPAGE = "https://github.com/MagicStack/asyncpg"
+LICENSE = "Apache-2.0"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=813b34b25fe7db380a4467c87e5728c9"
+
+SRC_URI += "file://run-ptest"
+SRC_URI[sha256sum] = "45e64e56714d888330b884aad1dfb363d0bf43fb343e3d1a8968525f3bade478"
+
+DEPENDS += "python3-packaging-native"
+
+inherit pypi python_setuptools_build_meta cython ptest-python-pytest
+
+RDEPENDS:${PN} += "\
+    python3-asyncio \
+    python3-json \
+    python3-logging \
+    python3-netclient \
+"
+RDEPENDS:${PN}-ptest += "\
+    postgresql \
+    postgresql-contrib \
+    postgresql-timezone \
+    python3-distro \
+"

-- 
2.56.1

