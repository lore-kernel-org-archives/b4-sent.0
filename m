From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:06 +0100
Subject: [meta-python][PATCH v2 04/11] python3-sqlalchemy: upgrade 2.0.54
 -> 2.1.10
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-4-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=3227;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=8ZuoHhKKOFIGfjPsPmwmx+NXBlfFQAFJjWbCeqVApmc=;
 b=zvy5SuCWn0EL47LNJKsplfO+DTZgk+G80noN3Dn2R0XBKqw0n87u5BKCQZ1w/ZDMzuZrUx+Xx
 j/pCDtEp4OPAcaQhhi45jmedLDBtGx/mTjenDBlBX06784BuxZq+sq/
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a patch to build with Cython 3.2, openembedded-core does not have 3.3 yet.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../0001-pyproject.toml-accept-Cython-3.2.patch    | 34 ++++++++++++++++++++++
 ...hemy_2.0.54.bb => python3-sqlalchemy_2.1.10.bb} |  6 +++-
 2 files changed, 39 insertions(+), 1 deletion(-)

diff --git a/meta-python/recipes-devtools/python/python3-sqlalchemy/0001-pyproject.toml-accept-Cython-3.2.patch b/meta-python/recipes-devtools/python/python3-sqlalchemy/0001-pyproject.toml-accept-Cython-3.2.patch
new file mode 100644
index 0000000000..12059c192f
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-sqlalchemy/0001-pyproject.toml-accept-Cython-3.2.patch
@@ -0,0 +1,34 @@
+From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
+From: Thomas Roos <thomas@roosesweb.de>
+Date: Sun, 20 Dec 2026 14:31:32 +0100
+Subject: [PATCH] pyproject.toml: accept Cython 3.2
+
+oe-core still ships Cython 3.2.9; the 3.3 upgrade is held back by a
+reproducibility bug (https://github.com/cython/cython/issues/8136).
+
+SQLAlchemy 2.1 builds with Cython 3.2.9: built with 3.2.9 and with
+3.3.2, the C extensions load and test/base, test/sql, test/engine and
+test/orm/test_query.py give the same result (11389 passed; one failure
+in both, from running the tests against the installed package).
+
+Drop once oe-core has Cython >= 3.3.
+
+Upstream-Status: Inappropriate [oe-core specific]
+Signed-off-by: Thomas Roos <thomas@roosesweb.de>
+---
+ pyproject.toml | 2 +-
+ 1 file changed, 1 insertion(+), 1 deletion(-)
+
+diff --git a/pyproject.toml b/pyproject.toml
+index a1bf2e8..a7e3b47 100644
+--- a/pyproject.toml
++++ b/pyproject.toml
+@@ -2,7 +2,7 @@
+ build-backend = "setuptools.build_meta"
+ requires = [
+     "setuptools>=77.0.3",
+-    "cython>=3.3; platform_python_implementation == 'CPython'", # Skip cython when using pypy
++    "cython>=3.2; platform_python_implementation == 'CPython'", # Skip cython when using pypy
+ ]
+ 
+ 
diff --git a/meta-python/recipes-devtools/python/python3-sqlalchemy_2.0.54.bb b/meta-python/recipes-devtools/python/python3-sqlalchemy_2.1.10.bb
similarity index 72%
rename from meta-python/recipes-devtools/python/python3-sqlalchemy_2.0.54.bb
rename to meta-python/recipes-devtools/python/python3-sqlalchemy_2.1.10.bb
index ce9553f02c..31661e6e82 100644
--- a/meta-python/recipes-devtools/python/python3-sqlalchemy_2.0.54.bb
+++ b/meta-python/recipes-devtools/python/python3-sqlalchemy_2.1.10.bb
@@ -4,10 +4,14 @@ HOMEPAGE = "https://www.sqlalchemy.org/"
 LICENSE = "MIT"
 LIC_FILES_CHKSUM = "file://LICENSE;md5=53a9111717b305b0fae0d704a24925c3"
 
-SRC_URI[sha256sum] = "baa8521e8ee9f24e75dfc7aaabc08020e551ef0d48d7c3e3536f5cddf277586b"
+SRC_URI += "file://0001-pyproject.toml-accept-Cython-3.2.patch"
+SRC_URI[sha256sum] = "fea5643722303be9cd9a9bb18924fb451046522d3a83d9b1dea118411575b182"
 
 inherit pypi python_setuptools_build_meta cython
 
+# Fail instead of silently building the pure Python fallback
+export REQUIRE_SQLALCHEMY_CEXT = "1"
+
 RDEPENDS:${PN} += " \
     python3-asyncio \
     python3-compression \

-- 
2.56.1

