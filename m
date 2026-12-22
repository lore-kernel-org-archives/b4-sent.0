From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:33 +0100
Subject: [meta-python][PATCH 04/12] python3-meteorjson-orjson: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-4-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1311;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=gOgY6sKZsfDJU3DHeVPWbgx7m3UxZUqeGcMihu9mD8c=;
 b=kB4TDkYvVpMI3qPAPcQax4D9lbWxto4zEykOu+mxgwxYnr6amBYRtgJNvs+61Bx31kdBrVtF5
 p/jvC9WgDQnBZ4FImjFMjNueDLFW4A45ElflNd2o7ujkdrMtj1yEKz1
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Provides the orjson module on top of meteorjson.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../python/python3-meteorjson-orjson_0.1.0.bb           | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb b/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb
new file mode 100644
index 0000000000..22c9379a58
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-meteorjson-orjson_0.1.0.bb
@@ -0,0 +1,17 @@
+SUMMARY = "Makes 'import orjson' use meteorjson"
+DESCRIPTION = "Installs a startup (.pth) hook that redirects every import \
+of orjson to meteorjson, the patched fork of orjson, including the \
+imports inside other packages."
+HOMEPAGE = "https://pypi.org/project/meteorjson-orjson/"
+LICENSE = "MPL-2.0"
+LIC_FILES_CHKSUM = "file://_meteorjson_orjson/__init__.py;beginline=1;endline=1;md5=dac675beff0095248c84229fa957e7cd"
+
+SRC_URI[sha256sum] = "b43973a9496bf1c36de33bd3a065e1031f2fc6e3c6779024d774e8c3ba02a652"
+
+PYPI_PACKAGE = "meteorjson_orjson"
+
+inherit pypi python_uv_build
+
+FILES:${PN} += "${PYTHON_SITEPACKAGES_DIR}/meteorjson_orjson_startup.*"
+
+RDEPENDS:${PN} += "python3-meteorjson"

-- 
2.56.1

