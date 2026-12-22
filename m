From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:38 +0100
Subject: [meta-python][PATCH 09/12] python3-pyzipper: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-9-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1157;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=osM4jILoxBKQTftj0dsRtCQ+GOzbFETOGU7UaDmgPWM=;
 b=Ls05BtCgYUv8INw+pC1+yYix6dUbcWvSh2paiNFvD6wCtQ0rO3yaia6RxTkWe/RNcC6iFNNmV
 b1nHUuQ1AcTBihWGgmaEqBZKPFkwNGA4WO08vjb9F8wJW1hdDClYqIo
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reads and writes AES encrypted zip files, used by xknxproject.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../recipes-devtools/python/python3-pyzipper_0.3.6.bb      | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-pyzipper_0.3.6.bb b/meta-python/recipes-devtools/python/python3-pyzipper_0.3.6.bb
new file mode 100644
index 0000000000..b25433a9b9
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-pyzipper_0.3.6.bb
@@ -0,0 +1,14 @@
+SUMMARY = "Replacement for zipfile that reads and writes AES encrypted zip files"
+DESCRIPTION = "pyzipper is a fork of the zipfile module that can also read and write zip files with WinZip AES encryption."
+HOMEPAGE = "https://github.com/danifus/pyzipper"
+LICENSE = "MIT"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=4a6ce89f8836606b2fa79b7d8e898868"
+
+SRC_URI[sha256sum] = "0adca90a00c36a93fbe49bfa8c5add452bfe4ef85a1b8e3638739dd1c7b26bfc"
+
+inherit pypi python_setuptools_build_meta
+
+RDEPENDS:${PN} += "\
+    python3-compression \
+    python3-pycryptodomex \
+"

-- 
2.56.1

