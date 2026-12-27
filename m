From: Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
Date: Sun, 27 Dec 2026 20:03:27 +0530
Subject: [PATCH] docs: kdoc: make KdocConfig.warning() a method
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-kdoc-mock-warning-v1-1-41e04d6780b4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgM2goJXEQdNYw1iKy2oIL27x
 fEN/7+QJKokGKoXolyaNPgCU1fA2+ydoNpioIY6Q9TjbgPjEXjHe45evUMmIy3zstpugdKdUVZ
 9/uc45fwB3KfXbWMAAAA=
X-Change-ID: 20261227-kdoc-mock-warning-c21e3ccbfd6b
To: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-doc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798382008; l=3881;
 i=prateekshitjaiswal73@gmail.com; s=20261107; h=from:subject:message-id;
 bh=CFoYNv4Np0vLQVURM0bsmJJzxxtEoTustKoGHQG0VW8=;
 b=89nkUicGxL91fr/luE+QEWx5Xxf7Fo7/ohuXbeRNFGh/AISmfJ8bSge9pc/kE2o9icBpLym0b
 sQZZnQoBxfUAZ4636TThCICp1XLbJpmy1U5l6h1jB017EN2AwZvw6oP
X-Developer-Key: i=prateekshitjaiswal73@gmail.com; a=ed25519;
 pk=Z9QqjsqOUk3AvD5zQ8B+Kufufuvk9wEO7eT9m1nMJdo=
X-Endpoint-Received: by B4 Relay for prateekshitjaiswal73@gmail.com/20261107 with auth_id=1445
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KdocConfig.__init__() binds self.warning to self.log.warning at
construction time. Subclasses therefore cannot override warning(), and
replacing self.log later does not change where config.warning() goes.

MockKdocConfig ran into both. It defined warning() and swapped self.log
for a logger with a MockLogging handler after super().__init__(), but
config.warning() still called the original kdoc_files.py logger. Tests
had to patch config.warning instead of reading the handler.

Define warning() as a method that uses self.log at call time. Drop the
mock's now-redundant warning(), whose docstring claimed it counted
errors, which it never did.

KernelFiles still replaces config.warning with its counting version, so
kernel-doc and the Sphinx build behave as before.

The new TestKdocConfig.test_warning fails without the fix (0 != 1).
All 133 unit tests pass. kernel-doc -none, -rst and -Werror over 10319
files produce identical output before and after.

The problem was found with the help of an AI coding assistant
(Claude Code); I wrote the code and have reviewed and tested the result.

Fixes: eea0d807dbd4 ("docs: test_kdoc_parser: add support for dynamic test creation")
Link: https://lore.kernel.org/r/20261114-kdoc-dup-warnings-v1-0-265f89bc3f9c@gmail.com
Signed-off-by: Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>
---
This is the separate fix offered in the cover letter of the "print each
warning once, and only for selected symbols" series (Link above).

The existing patch.object(self.config, 'warning') uses in
test_kdoc_parser.py still work and are left alone; switching them to
the handler can be done separately if wanted.
---
 tools/lib/python/kdoc/kdoc_files.py |  6 +++++-
 tools/unittests/test_kdoc_parser.py | 21 ++++++++++++++++-----
 2 files changed, 21 insertions(+), 6 deletions(-)

diff --git a/tools/lib/python/kdoc/kdoc_files.py b/tools/lib/python/kdoc/kdoc_files.py
index ed82b6e6ab25..48f2cbed431c 100644
--- a/tools/lib/python/kdoc/kdoc_files.py
+++ b/tools/lib/python/kdoc/kdoc_files.py
@@ -107,7 +107,11 @@ class KdocConfig():
         else:
             self.log = logging.getLogger(__file__)
 
-        self.warning = self.log.warning
+    def warning(self, msg):
+        """Ancillary routine to output a warning."""
+
+        self.log.warning(msg)
+
 
 class KernelFiles():
     """
diff --git a/tools/unittests/test_kdoc_parser.py b/tools/unittests/test_kdoc_parser.py
index 21462a1c391b..955ade86ea1d 100755
--- a/tools/unittests/test_kdoc_parser.py
+++ b/tools/unittests/test_kdoc_parser.py
@@ -102,11 +102,6 @@ class MockKdocConfig(KdocConfig):
         self.handler = MockLogging()
         self.log.addHandler(self.handler)
 
-    def warning(self, msg):
-        """Ancillary routine to output a warning and increment error count."""
-
-        self.log.warning(msg)
-
 #
 # Helper class to generate KdocItem and validate its contents
 #
@@ -659,6 +654,22 @@ class TestUnusedWarnings(GenerateKdocItem):
         self.assertEqual(len(emitted), 1)
         self.assertIn("expecting prototype for to_user_ptr()", emitted[0])
 
+class TestKdocConfig(unittest.TestCase):
+    """
+    Test the KdocConfig class.
+    """
+
+    def setUp(self):
+        self.config = MockKdocConfig()
+
+    def test_warning(self):
+        """
+        Test that the warning method outputs a warning.
+        """
+        self.config.warning("test warning")
+        self.assertEqual(len(self.config.handler.messages), 1)
+        self.assertEqual(self.config.handler.messages[0], "test warning")
+
 #
 # Class and logic to create dynamic tests from YAML
 #

---
base-commit: a00e8c7502bc1581eaf561917d9bb0efc9658a9b
change-id: 20261227-kdoc-mock-warning-c21e3ccbfd6b

Best regards,
-- 
Prateekshit Jaiswal <prateekshitjaiswal73@gmail.com>

