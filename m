From: Daniel Turull <daniel.turull@ericsson.com>
Date: Fri, 11 Dec 2026 13:46:42 +0000
Subject: [PATCH 1/2] lib/oe/patch: add get_upstream_status()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-spdx-upstream-v1-1-73b9255b3213@ericsson.com>
References: <20261211-spdx-upstream-v1-0-73b9255b3213@ericsson.com>
In-Reply-To: <20261211-spdx-upstream-v1-0-73b9255b3213@ericsson.com>
To: JPEWhacker@gmail.com, openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796996817; l=3972;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=QQsrduoqDIeUkjp0V1Uq7Uk9g5iEw9NAefL0tm53Ptk=;
 b=Ltd+4onlXu5U876VL+jq+wWwqp0bt6b7H3x4/7aLfSb+l2DB8QLWS2rwMgkM3+45HFMaAS5Du
 shIqkG/BMVjCNFSfhHa0XGnpIM3r2jhM0wYgh7NlI9O9zg72XOPoBQ0
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a helper that returns the status and detail of the Upstream-Status
of a patch. The SPDX generation uses it in the next patch to get the
upstream URLs of backports. The regex of
oe.qa.check_upstream_status() is moved unchanged to oe.patch to share
it, so the patch-status QA check does not change.

Tested with oe-selftest -r oelib.patch.

AI-Generated: Uses Kiro (claude-sonnet-5.5)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta/lib/oe/patch.py                        | 12 ++++++++++++
 meta/lib/oe/qa.py                           |  3 ++-
 meta/lib/oeqa/selftest/cases/oelib/patch.py | 23 +++++++++++++++++++++++
 3 files changed, 37 insertions(+), 1 deletion(-)

diff --git a/meta/lib/oe/patch.py b/meta/lib/oe/patch.py
index f8fc63ac00..2dba43f901 100644
--- a/meta/lib/oe/patch.py
+++ b/meta/lib/oe/patch.py
@@ -6,6 +6,7 @@
 
 import os
 import errno
+import re
 import shlex
 import subprocess
 import oe.path
@@ -926,6 +927,17 @@ def patch_path(url, fetch, unpackdir, expand=True):
 
     return local
 
+UPSTREAM_STATUS_RE = re.compile(r"^Upstream-Status: (Pending|Submitted|Denied|Inappropriate|Backport|Inactive-Upstream)( .+)?$", re.MULTILINE)
+
+def get_upstream_status(patch_file):
+    """Return (status, detail) from the Upstream-Status of a patch, or None"""
+
+    with open(patch_file, encoding='utf-8', errors='ignore') as f:
+        for line in f:
+            match = UPSTREAM_STATUS_RE.match(line)
+            if match:
+                return match.group(1), (match.group(2) or "").strip()
+
 def src_patches(d, all=False, expand=True):
     unpackdir = d.getVar('UNPACKDIR')
     fetch = bb.fetch.Fetch([], d)
diff --git a/meta/lib/oe/qa.py b/meta/lib/oe/qa.py
index cd36cb5070..f876035707 100644
--- a/meta/lib/oe/qa.py
+++ b/meta/lib/oe/qa.py
@@ -225,8 +225,9 @@ def exit_if_errors(d):
 
 def check_upstream_status(fullpath):
     import re
+    import oe.patch
     kinda_status_re = re.compile(r"^.*upstream.*status.*$", re.IGNORECASE | re.MULTILINE)
-    strict_status_re = re.compile(r"^Upstream-Status: (Pending|Submitted|Denied|Inappropriate|Backport|Inactive-Upstream)( .+)?$", re.MULTILINE)
+    strict_status_re = oe.patch.UPSTREAM_STATUS_RE
     guidelines = "https://docs.yoctoproject.org/contributor-guide/recipe-style-guide.html#patch-upstream-status"
 
     with open(fullpath, encoding='utf-8', errors='ignore') as f:
diff --git a/meta/lib/oeqa/selftest/cases/oelib/patch.py b/meta/lib/oeqa/selftest/cases/oelib/patch.py
index 1b7d17813e..ffeb3e342e 100644
--- a/meta/lib/oeqa/selftest/cases/oelib/patch.py
+++ b/meta/lib/oeqa/selftest/cases/oelib/patch.py
@@ -62,6 +62,29 @@ class TestRunCmd(TestCase):
         self.assertEqual(ctx.exception.status, 127)
 
 
+class TestUpstreamStatus(TestCase):
+    def setUp(self):
+        temporary_directory = tempfile.TemporaryDirectory(
+            prefix="oe-upstream-status-")
+        self.addCleanup(temporary_directory.cleanup)
+        self.patch = os.path.join(temporary_directory.name, "test.patch")
+
+    def write(self, header):
+        with open(self.patch, "w") as f:
+            f.write("Subject: test\n\n%s\n---\n" % header)
+        return self.patch
+
+    def test_get_upstream_status(self):
+        self.assertEqual(
+            oe.patch.get_upstream_status(self.write("Upstream-Status: Backport [https://example.com/c/1]")),
+            ("Backport", "[https://example.com/c/1]"))
+        self.assertEqual(
+            oe.patch.get_upstream_status(self.write("Upstream-Status: Backport")),
+            ("Backport", ""))
+        self.assertIsNone(
+            oe.patch.get_upstream_status(self.write("Signed-off-by: OE Test <oe-test@example.com>")))
+
+
 class TestPatchTree(TestCase):
     def test_push_run_false_returns_argv(self):
         with tempfile.TemporaryDirectory(prefix="oe-patchtree-run-false-") as tmpdir:

-- 
2.51.0

