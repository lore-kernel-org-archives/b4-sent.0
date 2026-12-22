From: Thomas Roos <thomas@roosesweb.de>
Date: Tue, 22 Dec 2026 17:54:39 +0100
Subject: [meta-python][PATCH 10/12] python3-striprtf: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-to-meta-python-v1-10-c8dba9241292@roosesweb.de>
References: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
In-Reply-To: <20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de>
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797958469; l=1018;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=9eIjwNGggF4QDG385Mr4x1fviZOz6CkGLBp3H8BIHmk=;
 b=L5/9IwPbpS4jm/dBJr33hpo88gdmhHYxZUWp8x1xzyM3ukXm8g9W5kUUhoGiGtY4R4bPqRlax
 uhynwXi8CioC18DY91O34GLRGbkqNAbVW14W+6ERluoVYJQDi9jt8hI
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Converts RTF to plain text, used by xknxproject.

AI-Generated: Claude Code
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 .../recipes-devtools/python/python3-striprtf_0.0.29.bb        | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb b/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb
new file mode 100644
index 0000000000..4a1003e3ee
--- /dev/null
+++ b/meta-python/recipes-devtools/python/python3-striprtf_0.0.29.bb
@@ -0,0 +1,11 @@
+SUMMARY = "Simple library to convert RTF to text"
+DESCRIPTION = "striprtf converts Rich Text Format (RTF) files to plain text."
+HOMEPAGE = "https://github.com/joshy/striprtf"
+LICENSE = "BSD-3-Clause"
+LIC_FILES_CHKSUM = "file://LICENSE;md5=7f34550ca55dff99b9d50c5b28f4c266"
+
+SRC_URI[sha256sum] = "5a822d075e17417934ed3add6fc79b5fc8fb544fe4370b2f894cdd28f0ddd78e"
+
+inherit pypi python_hatchling
+
+DEPENDS += "python3-hatch-vcs-native"

-- 
2.56.1

