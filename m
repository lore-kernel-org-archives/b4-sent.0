From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:31 +0100
Subject: [meta-python][PATCH 02/12] python3-pycryptodomex: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-2-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1751;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=7Mq9cRQqS5TFM2k1xUe+MBOfFtrupRc3K/6mhr0Yvr8=;
 b=BAp9+LaUbaNfzRt8IiVK6OmviMDGIarUK3amzMHZkwzSVtnGukkuUisJoex6mrqlroq6ji8EL
 tWj9IHlsqEZBMRHUugptajgV+Wd6OP6y+nUTGZShk7lWpi1ogumK2UD
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

openembedded-core dropped the recipe with the upgrade of pycryptodome to 4.
reolink-aio and other packages still import the Cryptodome namespace.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../python/python3-pycryptodomex_3.24.2.bb         | 32 ++++++++++++++++++++++
 1 file changed, 32 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-pycryptodomex_3.24.2.bb b/meta-python/recipes-devtools/python/python3-pycryptodomex_3.24.2.bb
new file mode 100644
index 0000000000..782dc47887
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pycryptodomex_3.24.2.bb
@@ -0,0 +1,32 @@
+SUMMARY = "Cryptographic library for Python (Cryptodome namespace)"
+DESCRIPTION = "PyCryptodomex is PyCryptodome installed under the Cryptodome \
+package name, independent of the old PyCrypto library. PyCryptodome 4.x \
+is only released as pycryptodome (Crypto namespace); the 3.x branch of \
+pycryptodomex still gets security fixes, and packages such as reolink-aio \
+import Cryptodome."
+HOMEPAGE = "https://www.pycryptodome.org"
+LICENSE = "BSD-2-Clause AND Unlicense"
+LIC_FILES_CHKSUM = "file://LICENSE.rst;md5=29242a70410a4eeff488a28164e7ab93"
+
+SRC_URI[sha256sum] = "e4dbc29e2575365d15e272f769329106277649aea081e2119cf43d66950f8f8f"
+
+inherit pypi python_setuptools_build_meta
+
+CVE_PRODUCT = "pycryptodome:pycryptodome pycryptodome:pycryptodomex"
+
+RDEPENDS:${PN} += "\
+    python3-cffi \
+    python3-ctypes \
+"
+
+PACKAGES =+ "${PN}-tests"
+
+FILES:${PN}-tests = " \
+    ${PYTHON_SITEPACKAGES_DIR}/Cryptodome/SelfTest/ \
+"
+
+RDEPENDS:${PN}-tests += "\
+    python3-unittest \
+"
+
+BBCLASSEXTEND = "native nativesdk"

-- 
2.56.1

