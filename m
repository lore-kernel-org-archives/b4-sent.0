From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:07 +0100
Subject: [meta-python][PATCH v2 05/11] python3-dpkt: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-5-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=2178;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=oTOR6437qDjqfozkuzoYzO4Slm9wz4mluhC/AiFjxOw=;
 b=YzcE7bvP92+Xwvb1wjSKZCVrGE5GN66RPjKXUjZL09oda73ZGmR8/cQlIouB1MUTqIdpQ/aQx
 m/dC5OBhbzPDzwg+Kd3b6WmrVhESMImvG7V4OqFecvLNt5Ku2aZBUkM
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Packet creation and parsing library, used by aiortsp.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../conf/include/ptest-packagelists-meta-python.inc       |  1 +
 .../recipes-devtools/python/python3-dpkt/run-ptest        |  3 +++
 meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb | 15 +++++++++++++++
 3 files changed, 19 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index 05f4e57cee..aef0b40622 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -25,6 +25,7 @@ PTESTS_FAST_META_PYTHON = "\
     python3-dasbus \
     python3-dominate \
     python3-dnspython \
+    python3-dpkt \
     python3-evdev \
     python3-execnet \
     python3-fastjsonschema \
diff --git a/meta-python/recipes-devtools/python/python3-dpkt/run-ptest b/meta-python/recipes-devtools/python/python3-dpkt/run-ptest
new file mode 100755
index 0000000000..1ea4c47b0e
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-dpkt/run-ptest
@@ -0,0 +1,3 @@
+#!/bin/sh
+# The tests are part of the modules.
+pytest --automake -o python_files='*.py' --pyargs dpkt
diff --git a/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb b/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb
new file mode 100644
index 0000000000..b5d11d60c4
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb
@@ -0,0 +1,15 @@
+SUMMARY = "Fast and simple packet creation and parsing"
+DESCRIPTION = "dpkt creates and parses packets and has definitions for the basic TCP/IP protocols."
+HOMEPAGE = "https://github.com/kbandla/dpkt"
+LICENSE = "BSD-3-Clause"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=331b9d636187a21a45111966949ad115"
+
+SRC_URI += "file://run-ptest"
+SRC_URI[sha256sum] = "43f8686e455da5052835fd1eda2689d51de3670aac9799b1b00cfd203927ee45"
+
+inherit pypi setuptools3 ptest-python-pytest
+
+RDEPENDS:${PN} += "\
+    python3-compression \
+    python3-netclient \
+"

-- 
2.56.1

