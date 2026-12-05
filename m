From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 05 Dec 2026 09:17:14 +0800
Subject: [PATCH 1/2] kunit: tool: Create missing parent directories for
 build_dir
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-patch-kunit-build-dir-v1-1-52d42f301f40@gmail.com>
References: <20261205-patch-kunit-build-dir-v1-0-52d42f301f40@gmail.com>
In-Reply-To: <20261205-patch-kunit-build-dir-v1-0-52d42f301f40@gmail.com>
To: Brendan Higgins <brendan.higgins@linux.dev>, 
 David Gow <david@davidgow.net>
Cc: Rae Moar <raemoar63@gmail.com>, Shuah Khan <skhan@linuxfoundation.org>, 
 Ryota Sakamoto <sakamo.ryota@gmail.com>, linux-kselftest@vger.kernel.org, 
 kunit-dev@googlegroups.com, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796433438; l=5833;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=2a1ljM4JsujP+53SPbrrARG4KthCh4GZcsripmDcmwE=;
 b=xiCc5fwIvFEY78eyQbuyyUMKgiRmNHPYcP3k6xiQ42U0iLAbd0Xa6iH2kp/qgUtzPvS1PDlxN
 m+7hig7lcaxBaEaGr3R/ClJW8W8IQ/Bw2aFb6j4HRY+QB44qibBeDNS
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

run_handler(), config_handler(), and LinuxSourceTree.build_config() use
os.mkdir() to create build_dir, which fails with FileNotFoundError when
any parent directory does not yet exist. This breaks nested --build_dir
paths (such as --build_dir=out/arm64) as well as KBUILD_OUTPUT when the
target directory has not been created yet, because kunit.py appends
.kunit to KBUILD_OUTPUT.

Replace the os.path.exists() check and os.mkdir() call with
os.makedirs(..., exist_ok=True) in run_handler(), config_handler(), and
LinuxSourceTree.build_config() so missing parent directories are created
automatically.

Update test_run_builddir_from_env to use a non-existent temporary
KBUILD_OUTPUT directory instead of /tmp, and add unit tests for nested
build_dir creation in KUnitMainTest and LinuxSourceTreeTest.

Fixes: 6ebf5866f2e8 ("kunit: tool: add Python wrappers for running KUnit tests")
Fixes: 5c7a4741431b ("kunit: respect KBUILD_OUTPUT env variable by default")
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 tools/testing/kunit/kunit.py           |  8 +++-----
 tools/testing/kunit/kunit_kernel.py    |  4 ++--
 tools/testing/kunit/kunit_tool_test.py | 35 +++++++++++++++++++++++++++++++---
 3 files changed, 37 insertions(+), 10 deletions(-)

diff --git a/tools/testing/kunit/kunit.py b/tools/testing/kunit/kunit.py
index 6db09144d7cf..5070a831e4e8 100755
--- a/tools/testing/kunit/kunit.py
+++ b/tools/testing/kunit/kunit.py
@@ -523,8 +523,7 @@ def tree_from_args(cli_args: argparse.Namespace) -> kunit_kernel.LinuxSourceTree
 
 
 def run_handler(cli_args: argparse.Namespace) -> None:
-	if not os.path.exists(cli_args.build_dir):
-		os.mkdir(cli_args.build_dir)
+	os.makedirs(cli_args.build_dir, exist_ok=True)
 
 	linux = tree_from_args(cli_args)
 	request = KunitRequest(build_dir=cli_args.build_dir,
@@ -550,9 +549,8 @@ def run_handler(cli_args: argparse.Namespace) -> None:
 
 
 def config_handler(cli_args: argparse.Namespace) -> None:
-	if cli_args.build_dir and (
-			not os.path.exists(cli_args.build_dir)):
-		os.mkdir(cli_args.build_dir)
+	if cli_args.build_dir:
+		os.makedirs(cli_args.build_dir, exist_ok=True)
 
 	linux = tree_from_args(cli_args)
 	request = KunitConfigRequest(build_dir=cli_args.build_dir,
diff --git a/tools/testing/kunit/kunit_kernel.py b/tools/testing/kunit/kunit_kernel.py
index 58557c47d85f..5294786442fe 100644
--- a/tools/testing/kunit/kunit_kernel.py
+++ b/tools/testing/kunit/kunit_kernel.py
@@ -295,8 +295,8 @@ class LinuxSourceTree:
 
 	def build_config(self, build_dir: str, make_options: Optional[List[str]]) -> bool:
 		kconfig_path = get_kconfig_path(build_dir)
-		if build_dir and not os.path.exists(build_dir):
-			os.mkdir(build_dir)
+		if build_dir:
+			os.makedirs(build_dir, exist_ok=True)
 		try:
 			self._kconfig = self._ops.make_arch_config(self._kconfig)
 			self._kconfig.write_to_file(kconfig_path)
diff --git a/tools/testing/kunit/kunit_tool_test.py b/tools/testing/kunit/kunit_tool_test.py
index 11b8f6dc88ae..95809cdec7d2 100755
--- a/tools/testing/kunit/kunit_tool_test.py
+++ b/tools/testing/kunit/kunit_tool_test.py
@@ -647,6 +647,18 @@ class LinuxSourceTreeTest(unittest.TestCase):
 			self.assertTrue(tree.build_reconfig(build_dir, make_options=[]))
 			mock_build_config.assert_called_once_with(build_dir, [])
 
+	def test_build_config_creates_nested_builddir(self):
+		with tempfile.TemporaryDirectory('') as tmpdir:
+			build_dir = os.path.join(tmpdir, 'nested', 'arm64')
+			tree = kunit_kernel.LinuxSourceTree(build_dir, kunitconfig_paths=[os.devnull])
+			tree._ops = kunit_kernel.LinuxSourceTreeOperations('none', None)
+			with mock.patch.object(tree._ops, 'make_olddefconfig') as mock_olddefconfig:
+				self.assertTrue(tree.build_config(build_dir, make_options=[]))
+				mock_olddefconfig.assert_called_once_with(build_dir, [])
+			self.assertTrue(os.path.isdir(build_dir))
+			self.assertTrue(os.path.isfile(kunit_kernel.get_kconfig_path(build_dir)))
+			self.assertTrue(os.path.isfile(kunit_kernel.get_old_kunitconfig_path(build_dir)))
+
 	# TODO: add more test cases.
 
 
@@ -870,15 +882,32 @@ class KUnitMainTest(unittest.TestCase):
 			args=None, build_dir=build_dir, filter_glob='', filter='', filter_action=None, timeout=300)
 		self.print_mock.assert_any_call(StrContains('Testing complete.'))
 
-	@mock.patch.dict(os.environ, {'KBUILD_OUTPUT': '/tmp'})
 	def test_run_builddir_from_env(self):
-		build_dir = '/tmp/.kunit'
-		kunit.main(['run'])
+		with tempfile.TemporaryDirectory() as tmpdir:
+			output = os.path.join(tmpdir, 'build')
+			build_dir = os.path.join(output, '.kunit')
+			with mock.patch.dict(os.environ, {'KBUILD_OUTPUT': output}):
+				kunit.main(['run'])
+			self.assertTrue(os.path.isdir(build_dir))
 		self.assertEqual(self.linux_source_mock.build_reconfig.call_count, 1)
 		self.linux_source_mock.run_kernel.assert_called_once_with(
 			args=None, build_dir=build_dir, filter_glob='', filter='', filter_action=None, timeout=300)
 		self.print_mock.assert_any_call(StrContains('Testing complete.'))
 
+	def test_commands_create_nested_builddir(self):
+		def init_linux(build_dir, **kwargs):
+			self.assertTrue(os.path.isdir(build_dir))
+			return self.linux_source_mock
+
+		self.mock_linux_init.side_effect = init_linux
+		with tempfile.TemporaryDirectory() as tmpdir:
+			for command in ('config', 'run'):
+				with self.subTest(command=command):
+					self.mock_linux_init.reset_mock()
+					build_dir = os.path.join(tmpdir, command, 'arm64')
+					kunit.main([command, '--build_dir', build_dir])
+					self.mock_linux_init.assert_called_once()
+
 	@mock.patch.dict(os.environ, {'KBUILD_OUTPUT': '/tmp'})
 	def test_run_builddir_override(self):
 		build_dir = '.kunit'

-- 
Git-157)

