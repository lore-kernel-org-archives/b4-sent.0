From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 05 Dec 2026 09:17:15 +0800
Subject: [PATCH 2/2] kunit: tool: Create missing build directory before
 build
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-patch-kunit-build-dir-v1-2-52d42f301f40@gmail.com>
References: <20261205-patch-kunit-build-dir-v1-0-52d42f301f40@gmail.com>
In-Reply-To: <20261205-patch-kunit-build-dir-v1-0-52d42f301f40@gmail.com>
To: Brendan Higgins <brendan.higgins@linux.dev>, 
 David Gow <david@davidgow.net>
Cc: Rae Moar <raemoar63@gmail.com>, Shuah Khan <skhan@linuxfoundation.org>, 
 Ryota Sakamoto <sakamo.ryota@gmail.com>, linux-kselftest@vger.kernel.org, 
 kunit-dev@googlegroups.com, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796433438; l=2338;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=IFDQc1NrqCKp21vrLIEIvRBlaaN6jaxFvAmjvQ19VHc=;
 b=xRemJuovD8y1a3ax65AaKLsLPIjGwofpXRck/CHmGyddBoCJ5GfXBnXKv42OQ0BcuplfELRa8
 X7WUAB9YnXECk8GB+l3N1ZFPvvy73O77jXof0IQoOLHu28ZVe8+TdKH
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 1ee2ba89bea8 ("kunit: tool: make `build` subcommand also
reconfigure if needed") made kunit.py build run configuration before
building, so it can be used standalone without first running
kunit.py config. However, unlike run_handler() and config_handler(),
build_handler() does not create build_dir before calling
tree_from_args(). Because LinuxSourceTree.__init__() copies the default
.kunitconfig into build_dir when no --kunitconfig is given, running
kunit.py build on a clean checkout or with a non-existent build
directory fails with FileNotFoundError before configuring or building
the kernel.

Create cli_args.build_dir with os.makedirs(..., exist_ok=True) when
non-empty in build_handler() before calling tree_from_args(), matching
config_handler(). Extend test_commands_create_nested_builddir to cover
the build subcommand.

Fixes: 1ee2ba89bea8 ("kunit: tool: make `build` subcommand also reconfigure if needed")
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 tools/testing/kunit/kunit.py           | 3 +++
 tools/testing/kunit/kunit_tool_test.py | 2 +-
 2 files changed, 4 insertions(+), 1 deletion(-)

diff --git a/tools/testing/kunit/kunit.py b/tools/testing/kunit/kunit.py
index 5070a831e4e8..312e184f1a52 100755
--- a/tools/testing/kunit/kunit.py
+++ b/tools/testing/kunit/kunit.py
@@ -564,6 +564,9 @@ def config_handler(cli_args: argparse.Namespace) -> None:
 
 
 def build_handler(cli_args: argparse.Namespace) -> None:
+	if cli_args.build_dir:
+		os.makedirs(cli_args.build_dir, exist_ok=True)
+
 	linux = tree_from_args(cli_args)
 	request = KunitBuildRequest(build_dir=cli_args.build_dir,
 					make_options=cli_args.make_options,
diff --git a/tools/testing/kunit/kunit_tool_test.py b/tools/testing/kunit/kunit_tool_test.py
index 95809cdec7d2..921907c5771a 100755
--- a/tools/testing/kunit/kunit_tool_test.py
+++ b/tools/testing/kunit/kunit_tool_test.py
@@ -901,7 +901,7 @@ class KUnitMainTest(unittest.TestCase):
 
 		self.mock_linux_init.side_effect = init_linux
 		with tempfile.TemporaryDirectory() as tmpdir:
-			for command in ('config', 'run'):
+			for command in ('config', 'build', 'run'):
 				with self.subTest(command=command):
 					self.mock_linux_init.reset_mock()
 					build_dir = os.path.join(tmpdir, command, 'arm64')

-- 
Git-157)

