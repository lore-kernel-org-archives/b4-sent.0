From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:05 +0100
Subject: [meta-python][PATCH v2 03/11] python3-meteorjson-orjson: add
 recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-3-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=2785;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=T9iKgwJiqLNKztpEuIlqmGf4FW4BeKZMA9yRVMmBdvk=;
 b=DmyITJj0m+e9kKPM/tLbRDsiFG1J2tjqzzMigM9OSwR2zFw30qzBRUpHQ7fA4qzB3lE3KHU8X
 dkaTvyQtkVHC0Qd8BrMPe/oP8+ACRNZkcuLlzNdaM5JCe1G4hU2O70J
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Provides the orjson module on top of meteorjson.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../include/ptest-packagelists-meta-python.inc     |  1 +
 .../python3-meteorjson-orjson/test_orjson.py       | 12 ++++++++++++
 .../python/python3-meteorjson-orjson_0.1.0.bb      | 22 ++++++++++++++++++++++
 3 files changed, 35 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 3bca840e07..05f4e57cee 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -52,6 +52,7 @@ PTESTS_FAST_META_PYTHON = "\
     python3-iso3166 \
     python3-jdcal \
     python3-jsmin \
+    python3-meteorjson-orjson \
     python3-msgpack \
     python3-multidict \
     python3-netaddr \
diff --git a/meta-python/recipes-devtools/python/python3-meteorjson-orjson/test_orjson.py b/meta-python/recipes-devtools/python/python3-meteorjson-orjson/test_orjson.py
new file mode 100644
index 0000000000..cb2ddbd1e4
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-meteorjson-orjson/test_orjson.py
@@ -0,0 +1,12 @@
+import meteorjson
+import orjson
+
+
+def test_orjson_is_meteorjson():
+    assert orjson.dumps is meteorjson.dumps
+    assert orjson.loads is meteorjson.loads
+
+
+def test_roundtrip():
+    data = {"a": [1, 2.5, None, True], "b": "\u00e4"}
+    assert orjson.loads(orjson.dumps(data)) == data
diff --git a/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb b/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb
new file mode 100644
index 0000000000..1068e6e8a3
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb
@@ -0,0 +1,22 @@
+SUMMARY = "Makes 'import orjson' use meteorjson"
+DESCRIPTION = "Installs a startup (.pth) hook that redirects every import \
+of orjson to meteorjson, the patched fork of orjson, including the \
+imports inside other packages."
+HOMEPAGE = "https://pypi.org/project/meteorjson-orjson/"
+LICENSE = "MPL-2.0"
+LIC_FILES_CHKSUM = "file://_meteorjson_orjson/__init__.py;beginline=1;endline=1;md5=dac675beff0095248c84229fa957e7cd"
+
+SRC_URI += "file://test_orjson.py"
+SRC_URI[sha256sum] = "b43973a9496bf1c36de33bd3a065e1031f2fc6e3c6779024d774e8c3ba02a652"
+
+PYPI_PACKAGE = "meteorjson_orjson"
+
+inherit pypi python_uv_build ptest-python-pytest
+
+do_install_ptest:append() {
+    install -m 0644 ${UNPACKDIR}/test_orjson.py ${D}${PTEST_PATH}/
+}
+
+FILES:${PN} += "${PYTHON_SITEPACKAGES_DIR}/meteorjson_orjson_startup.*"
+
+RDEPENDS:${PN} += "python3-meteorjson"

-- 
2.56.1

