From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:37 +0100
Subject: [meta-python][PATCH 08/12] python3-pyrate-limiter: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-8-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=2287;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=G/U9042hdiuIHnNVDm1iJT+keT53NLYEQO8qBzh2U3g=;
 b=/PVD0q3fb9iBaB3qZvS7xUITMCshysPtIx9axuwSVZ4zbLNj2oaJjFP7cZM5fppf1sf9X7U5l
 1TijxiVt3+PCNWi5dlZB3mLNf1kOPXonVjOWz83wJo0J7coxB3QU4o5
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
index a82b2772ff..6a241dd7b4 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -75,6 +75,7 @@ PTESTS_FAST_META_PYTHON = "\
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

