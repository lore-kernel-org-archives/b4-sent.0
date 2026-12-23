From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:10 +0100
Subject: [meta-python][PATCH v2 08/11] python3-pyzipper: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-8-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=8736;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=Y7T6+wiPQSHvTcP+zcshv12xDOd85NEalylCs3RitxA=;
 b=3LLfhH0MB5u3EZfF4yzO1eM9DjON8GVauKmIK5B3kqKOx0mDPjiQx2wXetLwVg6zx/MfZpzhr
 ZZby4TciYbZCckxO6Q1TVDBNB1xRXtfTcZchTLpTVYSDdS8OPUw8cBC
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A new dependency of xknxproject. pyzipper still imports the Cryptodome
namespace, which pycryptodome 4 no longer provides, so patch it to use
pycryptodome, as done for py7zr and pyjks.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../include/ptest-packagelists-meta-python.inc     |   1 +
 ...Use-pycryptodome-instead-of-pycryptodomex.patch | 106 +++++++++++++++++++++
 ...0002-pyproject.toml-only-package-pyzipper.patch |  28 ++++++
 .../python/python3-pyzipper/run-ptest              |   4 +
 .../python/python3-pyzipper_0.4.0.bb               |  29 ++++++
 5 files changed, 168 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 8bd6fd0f67..cace1f8329 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -95,6 +95,7 @@ PTESTS_FAST_META_PYTHON = "\
     python3-pytz \
     python3-pyyaml-include \
     python3-pydbus \
+    python3-pyzipper \
     python3-pyzmq \
     python3-rapidjson \
     python3-requests-file \
diff --git a/meta-python/recipes-devtools/python/python3-pyzipper/0001-Use-pycryptodome-instead-of-pycryptodomex.patch b/meta-python/recipes-devtools/python/python3-pyzipper/0001-Use-pycryptodome-instead-of-pycryptodomex.patch
new file mode 100644
index 0000000000..b3d6a1a520
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyzipper/0001-Use-pycryptodome-instead-of-pycryptodomex.patch
@@ -0,0 +1,106 @@
+From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
+From: Thomas Roos <thomas@roosesweb.de>
+Date: Wed, 23 Dec 2026 02:36:35 +0100
+Subject: [PATCH] Use pycryptodome instead of pycryptodomex
+
+pycryptodome 4 is no longer released as pycryptodomex (the Cryptodome
+namespace). Import from the Crypto namespace of pycryptodome instead.
+
+pycryptodome 4 also deprecates calling PBKDF2 without a hash module, so
+pass SHA1, which the WinZip AES format requires, explicitly.
+
+Upstream-Status: Submitted [https://github.com/danifus/pyzipper/pull/48]
+Signed-off-by: Thomas Roos <thomas@roosesweb.de>
+---
+ pyproject.toml           |  2 +-
+ pyzipper/zipfile_aes.py  | 18 ++++++++++--------
+ requirements_dev.txt     |  4 ++--
+ test/test_zipfile_aes.py |  6 +++---
+ 4 files changed, 16 insertions(+), 14 deletions(-)
+
+diff --git a/pyproject.toml b/pyproject.toml
+index d26a591..44be4e1 100644
+--- a/pyproject.toml
++++ b/pyproject.toml
+@@ -7,7 +7,7 @@ name = "pyzipper"
+ dynamic = ["version"]
+ requires-python = ">= 3.4"
+ dependencies = [
+-    'pycryptodomex',
++    'pycryptodome',
+ ]
+ authors = [
+   {name = "Daniel Hillier", email = "daniel.hillier@gmail.com"},
+diff --git a/pyzipper/zipfile_aes.py b/pyzipper/zipfile_aes.py
+index 138146d..fa45344 100644
+--- a/pyzipper/zipfile_aes.py
++++ b/pyzipper/zipfile_aes.py
+@@ -1,11 +1,11 @@
+ import struct
+ 
+-from Cryptodome.Protocol.KDF import PBKDF2
+-from Cryptodome.Cipher import AES
+-from Cryptodome.Hash import HMAC
+-from Cryptodome.Hash.SHA1 import SHA1Hash
+-from Cryptodome.Util import Counter
+-from Cryptodome import Random
++from Crypto.Protocol.KDF import PBKDF2
++from Crypto.Cipher import AES
++from Crypto.Hash import HMAC, SHA1
++from Crypto.Hash.SHA1 import SHA1Hash
++from Crypto.Util import Counter
++from Crypto import Random
+ 
+ from .zipfile import (
+     ZIP_BZIP2,
+@@ -54,7 +54,8 @@ class AESZipDecrypter(BaseZipDecrypter):
+         pwd_verify_length = 2
+         pwd_verify = encryption_header[salt_length:]
+         dkLen = 2*key_length + pwd_verify_length
+-        keymaterial = PBKDF2(pwd, salt, count=1000, dkLen=dkLen)
++        keymaterial = PBKDF2(pwd, salt, count=1000, dkLen=dkLen,
++                             hmac_hash_module=SHA1)
+ 
+         encpwdverify = keymaterial[2*key_length:]
+         if encpwdverify != pwd_verify:
+@@ -198,7 +199,8 @@ class AESZipEncrypter(BaseZipEncrypter):
+         self.salt = Random.new().read(self.salt_length)
+         pwd_verify_length = 2
+         dkLen = 2 * key_length + pwd_verify_length
+-        keymaterial = PBKDF2(pwd, self.salt, count=1000, dkLen=dkLen)
++        keymaterial = PBKDF2(pwd, self.salt, count=1000, dkLen=dkLen,
++                             hmac_hash_module=SHA1)
+ 
+         self.encpwdverify = keymaterial[2*key_length:]
+ 
+diff --git a/requirements_dev.txt b/requirements_dev.txt
+index 72c7aff..3725355 100644
+--- a/requirements_dev.txt
++++ b/requirements_dev.txt
+@@ -1,5 +1,5 @@
+-# fixed version of pycryptodomex so pyup bot can send PR's on updates
+-pycryptodomex==3.23.0
++# fixed version of pycryptodome so pyup bot can send PR's on updates
++pycryptodome==4.7.0
+ 
+ # testing dependencies
+ flake8==7.3.0
+diff --git a/test/test_zipfile_aes.py b/test/test_zipfile_aes.py
+index 3af7bdb..790c18d 100644
+--- a/test/test_zipfile_aes.py
++++ b/test/test_zipfile_aes.py
+@@ -18,11 +18,11 @@ FIXEDTEST_SIZE = 1000
+ 
+ 
+ try:
+-    import Cryptodome
++    import Crypto
+ except ImportError:
+-    Cryptodome = None
++    Crypto = None
+ 
+-requires_pycrypto = unittest.skipUnless(Cryptodome, 'requires pycryptodomex')
++requires_pycrypto = unittest.skipUnless(Crypto, 'requires pycryptodome')
+ 
+ 
+ @requires_pycrypto
diff --git a/meta-python/recipes-devtools/python/python3-pyzipper/0002-pyproject.toml-only-package-pyzipper.patch b/meta-python/recipes-devtools/python/python3-pyzipper/0002-pyproject.toml-only-package-pyzipper.patch
new file mode 100644
index 0000000000..bac5314f35
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyzipper/0002-pyproject.toml-only-package-pyzipper.patch
@@ -0,0 +1,28 @@
+From 0000000000000000000000000000000000000000 Mon Sep 17 00:00:00 2001
+From: Thomas Roos <thomas@roosesweb.de>
+Date: Wed, 23 Dec 2026 02:38:33 +0100
+Subject: [PATCH] pyproject.toml: only package pyzipper
+
+Without an explicit list, setuptools refuses to build when the source tree
+has another directory that looks like a package, for example the patches
+directory of quilt.
+
+Upstream-Status: Submitted [https://github.com/danifus/pyzipper/pull/48]
+Signed-off-by: Thomas Roos <thomas@roosesweb.de>
+---
+ pyproject.toml | 3 +++
+ 1 file changed, 3 insertions(+)
+
+diff --git a/pyproject.toml b/pyproject.toml
+index 44be4e1..e548e14 100644
+--- a/pyproject.toml
++++ b/pyproject.toml
+@@ -43,5 +43,8 @@ classifiers = [
+ [project.urls]
+ Homepage = "https://github.com/danifus/pyzipper"
+ 
++[tool.setuptools]
++packages = ["pyzipper"]
++
+ [tool.setuptools.dynamic]
+ version = {attr = "pyzipper.__version__.__version__"}
diff --git a/meta-python/recipes-devtools/python/python3-pyzipper/run-ptest b/meta-python/recipes-devtools/python/python3-pyzipper/run-ptest
new file mode 100755
index 0000000000..02c1782c21
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyzipper/run-ptest
@@ -0,0 +1,4 @@
+#!/bin/sh
+# test_support.py tests a copy of the CPython test helpers, not pyzipper, and
+# test_zipfile64.py needs several GB of disk space.
+pytest --automake test/test_zipfile.py test/test_zipfile2.py test/test_zipfile_aes.py
diff --git a/meta-python/recipes-devtools/python/python3-pyzipper_0.4.0.bb b/meta-python/recipes-devtools/python/python3-pyzipper_0.4.0.bb
new file mode 100644
index 0000000000..b3c43cd613
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyzipper_0.4.0.bb
@@ -0,0 +1,29 @@
+SUMMARY = "Replacement for zipfile that reads and writes AES encrypted zip files"
+DESCRIPTION = "pyzipper is a fork of the zipfile module that can also read and write zip files with WinZip AES encryption."
+HOMEPAGE = "https://github.com/danifus/pyzipper"
+LICENSE = "MIT AND Python-2.0.1"
+LIC_FILES_CHKSUM = "\
+    file://LICENSE;md5=071d2ac98270ded0aaee727c1d18f679 \
+    file://LICENSE.python;md5=c30da0578af74ac67958624d4efc9ad3 \
+"
+
+# The PyPI sdist lacks the tests.
+SRC_URI = "\
+    git://github.com/danifus/pyzipper.git;protocol=https;branch=master;tag=v${PV} \
+    file://0001-Use-pycryptodome-instead-of-pycryptodomex.patch \
+    file://0002-pyproject.toml-only-package-pyzipper.patch \
+    file://run-ptest \
+"
+SRCREV = "a814388f5a8a7b172ee2e2ca668fc33c7516e6bc"
+
+inherit python_setuptools_build_meta ptest-python-pytest
+
+PTEST_PYTEST_DIR = "test"
+
+RDEPENDS:${PN} += "\
+    python3-compression \
+    python3-pycryptodome \
+    python3-shell \
+    python3-threading \
+"
+RDEPENDS:${PN}-ptest += "python3-modules"

-- 
2.56.1

