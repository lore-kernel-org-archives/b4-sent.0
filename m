From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Thu, 03 Dec 2026 09:39:36 +0800
Subject: [PATCH] kconfig: tests: avoid mutating extra_env dicts in Conf
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-patch-kconfig-tests-extra-env-v1-1-e48cf80d6d59@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQqDMAwA0F+RnBeoFbexXxk71JhqNqjSZCKI/
 75Oj+/yNlDOwgqPaoPMi6hMqaC+VEBjSAOj9MXgnb/W3jU4B6MRPzSlKAMaqynyajkgpwWd7++
 xvTXUdg7KMWeOsh7/83Vav92byf4p7PsPH2bwZYEAAAA=
X-Change-ID: 20261203-patch-kconfig-tests-extra-env-02d8f573c5b0
To: Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>, 
 Julian Braha <julianbraha@gmail.com>, 
 Masahiro Yamada <yamada.masahiro@socionext.com>, 
 Ulf Magnusson <ulfalizer@gmail.com>
Cc: linux-kbuild@vger.kernel.org, Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796261978; l=4175;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=y1XITE1q1zR/O5GZh78iXD0JaXSbB45hmVbyMpMb7jA=;
 b=EtKAAs9PLWDKCPnuuRd4u9iLX8TnUUtSmkG+LcH1xHdP2xpgtpO+ZRQ1zyG9S97Ob8CRKfDV5
 e8N7iDlpuQlDubfTDk357EyzA6xeBD7neA02P8GN/K/yyUOaduumnFt
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Conf._run_conf() and Conf._allconfig() both use a mutable default
argument (extra_env={}) and mutate extra_env in place:

- Conf._allconfig() writes extra_env['KCONFIG_ALLCONFIG'] when
  all_config is set. After any call to allyesconfig(), allmodconfig(),
  allnoconfig(), or alldefconfig() with all_config, subsequent calls
  with all_config=None in the same pytest session inherit the stale
  KCONFIG_ALLCONFIG entry from the shared default dictionary.
- Conf._run_conf() writes extra_env['srctree'], mutating both its
  default dictionary and caller-owned dictionaries passed via
  extra_env (such as warn_changed_input in
  scripts/kconfig/tests/warn_changed_input/__init__.py).

Default extra_env to None in both methods. In _run_conf(), merge
extra_env into the local env dictionary and set env['srctree'] there
instead of mutating extra_env. In _allconfig(), build a fresh local
dictionary copy before inserting KCONFIG_ALLCONFIG.

Found with ruff (B006) and prepared with AI coding assistant help.
Verified with ruff (B006,F,E,W), scripts/checkpatch.pl --strict, and in
a Linux container with "make testconfig" (35 passed) plus an end-to-end
regression check against the compiled scripts/kconfig/conf binary
confirming no KCONFIG_ALLCONFIG leak across calls and no mutation of
caller-owned extra_env dictionaries.

Fixes: 022a4bf6b59d ("kconfig: tests: add framework for Kconfig unit testing")
Fixes: c9aa7d862144 ("kconfig: tests: support KCONFIG_SEED for the randconfig runner")
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 scripts/kconfig/tests/conftest.py | 16 ++++++++++------
 1 file changed, 10 insertions(+), 6 deletions(-)

diff --git a/scripts/kconfig/tests/conftest.py b/scripts/kconfig/tests/conftest.py
index d22c080a4e40..38e6ab2c264a 100644
--- a/scripts/kconfig/tests/conftest.py
+++ b/scripts/kconfig/tests/conftest.py
@@ -37,7 +37,7 @@ class Conf:
 
     # runners
     def _run_conf(self, mode, dot_config=None, out_file='.config',
-                  interactive=False, in_keys=None, extra_env={},
+                  interactive=False, in_keys=None, extra_env=None,
                   silent=False):
         """Run text-based Kconfig executable and save the result.
 
@@ -54,9 +54,6 @@ class Conf:
             command.append('-s')
         command += [mode, 'Kconfig']
 
-        # Override 'srctree' environment to make the test as the top directory
-        extra_env['srctree'] = self._test_dir
-
         # Clear all KCONFIG_* environment variables
         env = {
             varname: os.environ[varname]
@@ -64,6 +61,12 @@ class Conf:
             if not varname.startswith("KCONFIG_")
         }
 
+        if extra_env:
+            env.update(extra_env)
+
+        # Override 'srctree' environment to make the test as the top directory
+        env['srctree'] = self._test_dir
+
         # Run Kconfig in a temporary directory.
         # This directory is automatically removed when done.
         with tempfile.TemporaryDirectory() as temp_dir:
@@ -78,7 +81,7 @@ class Conf:
                                   stdout=subprocess.PIPE,
                                   stderr=subprocess.PIPE,
                                   cwd=temp_dir,
-                                  env=dict(env, **extra_env))
+                                  env=env)
 
             # If input key sequence is given, feed it to stdin.
             if in_keys:
@@ -176,7 +179,8 @@ class Conf:
         defconfig_path = os.path.join(self._test_dir, defconfig)
         return self._run_conf('--defconfig={}'.format(defconfig_path))
 
-    def _allconfig(self, mode, all_config, extra_env={}):
+    def _allconfig(self, mode, all_config, extra_env=None):
+        extra_env = dict(extra_env) if extra_env else {}
         if all_config:
             all_config_path = os.path.join(self._test_dir, all_config)
             extra_env['KCONFIG_ALLCONFIG'] = all_config_path

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-patch-kconfig-tests-extra-env-02d8f573c5b0

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

