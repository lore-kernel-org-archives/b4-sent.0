From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:09 +0100
Subject: [meta-python][PATCH v2 07/11] python3-pyrate-limiter: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-7-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=2287;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=1j2yqfNQfudKRWebCeqIBAbGtzzRS9ItuxIxIlyMxgE=;
 b=olamfqHkykDyuO6ZD9pW711/0Im1JLcLe1ioOMdv4fhE3Dn47Xiq978f8kCLwd2wr9mg5L6fC
 QAnCKBmqsOjC/cp6f732S+WpdK1Ty/6oujE3VkhdOv4TQyO2GruN1SJ
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rate limiter library, used by python-roborock.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../include/ptest-packagelists-meta-python.inc     |  1 +
 .../python/python3-pyrate-limiter_4.5.1.bb         | 34 ++++++++++++++++++++++
 2 files changed, 35 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 30ddfa4908..8bd6fd0f67 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -77,6 +77,7 @@ PTESTS_FAST_META_PYTHON = "\
     python3-pydantic \
     python3-pydantic-core \
     python3-pylint \
+    python3-pyrate-limiter \
     python3-python-dotenv \
     python3-python-multipart \
     python3-ptyprocess \
diff --git a/meta-python/recipes-devtools/python/python3-pyrate-limiter_4.5.1.bb b/meta-python/recipes-devtools/python/python3-pyrate-limiter_4.5.1.bb
new file mode 100644
index 0000000000..9fcbeac973
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyrate-limiter_4.5.1.bb
@@ -0,0 +1,34 @@
+SUMMARY = "Rate limiter using the leaky bucket algorithm"
+DESCRIPTION = "PyrateLimiter limits the rate of function calls and requests with the leaky bucket algorithm. It keeps its state in memory, SQLite, Redis or PostgreSQL."
+HOMEPAGE = "https://github.com/vutran1710/PyrateLimiter"
+LICENSE = "MIT"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=70f2270b882e7ad0d2faf8c30a4fab4f"
+
+SRC_URI[sha256sum] = "7f03c6a9235b00a4ba3c7b1e8cb6b23fbacc9d40b09f326220917a12ef22cc09"
+
+PYPI_PACKAGE = "pyrate_limiter"
+
+inherit pypi python_hatchling ptest-python-pytest
+
+DEPENDS += "python3-uv-dynamic-versioning-native"
+
+RDEPENDS:${PN} += "\
+    python3-asyncio \
+    python3-logging \
+    python3-multiprocessing \
+    python3-sqlite3 \
+"
+
+RDEPENDS:${PN}-ptest += "\
+    python3-aiohttp \
+    python3-filelock \
+    python3-httpx \
+    python3-httpx2 \
+    python3-pytest-asyncio \
+    python3-requests \
+"
+
+# The pytest configuration lives in pyproject.toml.
+do_install_ptest:append() {
+    install -m 0644 ${S}/pyproject.toml ${D}${PTEST_PATH}/
+}

-- 
2.56.1

