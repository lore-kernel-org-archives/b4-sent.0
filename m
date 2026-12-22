From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:35 +0100
Subject: [meta-python][PATCH 06/12] python3-dpkt: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-6-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1069;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=WuKUwkSYeZkSZFa9qfA21TMiKzmepExZUJwJlkh56mk=;
 b=tLHLC0BtDVmU5MKFQZGpucILum3KI+/E4jJTFs8C87NHBdC2e/LQwfXyfEbbdrFVwpQpDDytL
 ol0i3gehfNQCp9KOlltrr8Gu6GOrbDdupLUK+5t3C3X5AIGEhnuY/Tb
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Packet creation and parsing library, used by aiortsp.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb b/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb
new file mode 100644
index 0000000000..bb234d676f
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-dpkt_1.9.8.bb
@@ -0,0 +1,14 @@
+SUMMARY = "Fast and simple packet creation and parsing"
+DESCRIPTION = "dpkt creates and parses packets and has definitions for the basic TCP/IP protocols."
+HOMEPAGE = "https://github.com/kbandla/dpkt"
+LICENSE = "BSD-3-Clause"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=331b9d636187a21a45111966949ad115"
+
+SRC_URI[sha256sum] = "43f8686e455da5052835fd1eda2689d51de3670aac9799b1b00cfd203927ee45"
+
+inherit pypi setuptools3
+
+RDEPENDS:${PN} += "\
+    python3-compression \
+    python3-netclient \
+"

-- 
2.56.1

