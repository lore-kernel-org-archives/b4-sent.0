From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:36 +0100
Subject: [meta-python][PATCH 07/12] python3-aiortsp: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-7-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1869;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=1+Zhi7bBRuWbP8UMRjkR9gJuORyIZAo3F5jllkG4MOA=;
 b=h2eUyqGZ6pmdzBdTL1jc35LW+j2jfTTldAYDEsVv3lBbCU8lWzExC4piNynNjz/yD91oMxY+G
 W6cYdWuIAq9BJZFTqHtQn6ue4AywXWqwXhn8H2WiNXmhy7/HC4GA0G2
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Asyncio based RTSP library, used by reolink-aio.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../conf/include/ptest-packagelists-meta-python.inc   |  1 +
 .../recipes-devtools/python/python3-aiortsp_1.4.0.bb  | 19 +++++++++++++++++++
 2 files changed, 20 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 3bca840e07..a82b2772ff 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -8,6 +8,7 @@
 # ptests which take less than ~30s each
 PTESTS_FAST_META_PYTHON = "\
     python3-a2wsgi \
+    python3-aiortsp \
     python3-appdirs \
     python3-ansicolors \
     python3-asgiref \
diff --git a/meta-python/recipes-devtools/python/python3-aiortsp_1.4.0.bb b/meta-python/recipes-devtools/python/python3-aiortsp_1.4.0.bb
new file mode 100644
index 0000000000..b940f63c8f
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-aiortsp_1.4.0.bb
@@ -0,0 +1,19 @@
+SUMMARY = "Asyncio-based RTSP library, useful to receive video streams"
+DESCRIPTION = "aiortsp is an RTSP client library on top of asyncio. It controls sessions and receives RTP streams, for example from network cameras."
+HOMEPAGE = "https://github.com/marss/aiortsp"
+LICENSE = "LGPL-3.0-only"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=3000208d539ec061b899bce1d9ce9404"
+
+SRC_URI[sha256sum] = "6c2ae08ba78fd9b939a281365fdc323896ae5453c3e2c3c1c3dd43efb120928e"
+
+inherit pypi setuptools3 ptest-python-pytest
+
+RDEPENDS:${PN} += "\
+    python3-asyncio \
+    python3-dpkt (>=1.9) \
+    python3-json \
+    python3-logging \
+    python3-netclient \
+"
+
+RDEPENDS:${PN}-ptest += "python3-pytest-asyncio"

-- 
2.56.1

