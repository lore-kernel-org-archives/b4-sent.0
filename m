From: Thomas Roos <thomas@roosesweb.de>
Date: Wed, 23 Dec 2026 03:01:11 +0100
Subject: [meta-python][PATCH v2 09/11] python3-striprtf: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-to-meta-python-v2-9-e9ce0caf087a@roosesweb.de>
References: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
In-Reply-To: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=1728;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=6Uz+g+DnatgZKsbOT7DC7apktpkunWsLMsK182K/wrI=;
 b=fzBzI9/KT357CX/0g4UOpPs24R8MqnSHJxv/1jyS18GJdFv78Z4EAjFcLbpDb56lpqG9KEjNI
 cpP4TZ9LQOeAAO6E2R+3CbK3GeEiS03/NCT5LaJmP+vniQi7pUr8JIF
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Converts RTF to plain text, used by xknxproject.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 meta-python/conf/include/ptest-packagelists-meta-python.inc |  1 +
 .../recipes-devtools/python/python3-striprtf_0.0.29.bb      | 13 +++++++++++++
 2 files changed, 14 insertions(+)

diff --git a/meta-python/conf/include/ptest-packagelists-meta-python.inc b/meta-python/conf/include/ptest-packagelists-meta-python.inc
index cace1f8329..213b16d686 100644
--- a/meta-python/conf/include/ptest-packagelists-meta-python.inc
+++ b/meta-python/conf/include/ptest-packagelists-meta-python.inc
@@ -114,6 +114,7 @@ PTESTS_FAST_META_PYTHON = "\
     python3-soupsieve \
     python3-sqlparse \
     python3-starlette \
+    python3-striprtf \
     python3-tblib \
     python3-tenacity \
     python3-time-machine \
diff --git a/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb b/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb
new file mode 100644
index 0000000000..04c6158443
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb
@@ -0,0 +1,13 @@
+SUMMARY = "Simple library to convert RTF to text"
+DESCRIPTION = "striprtf converts Rich Text Format (RTF) files to plain text."
+HOMEPAGE = "https://github.com/joshy/striprtf"
+LICENSE = "BSD-3-Clause"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=7f34550ca55dff99b9d50c5b28f4c266"
+
+# The PyPI sdist lacks the tests.
+SRC_URI = "git://github.com/joshy/striprtf.git;protocol=https;branch=master;tag=v${PV}"
+SRCREV = "6365066867a5d94dff6d2d534e01138d34550d45"
+
+inherit python_hatchling ptest-python-pytest
+
+DEPENDS += "python3-hatch-vcs-native"

-- 
2.56.1

