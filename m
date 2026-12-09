From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:44 -0800
Subject: [PATCH v2 4/9] selftests: harness: Add test_harness_exit() helper
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-4-fa01689bdf1a@google.com>
References: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
In-Reply-To: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
To: Shuah Khan <shuah@kernel.org>, Kees Cook <kees@kernel.org>, 
 Andy Lutomirski <luto@amacapital.net>, Will Drewry <wad@chromium.org>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Darren Hart <dvhart@infradead.org>, 
 Davidlohr Bueso <dave@stgolabs.net>, 
 =?utf-8?q?Andr=C3=A9_Almeida?= <andrealmeid@igalia.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, 
 David Matlack <dmatlack@google.com>, Alex Williamson <alex@shazbot.org>, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 kvm@vger.kernel.org, netdev@vger.kernel.org, linux-nfs@vger.kernel.org, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <thomas.weissschuh@linutronix.de>, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <linux@weissschuh.net>, 
 Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=6313;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=0s2ctJzj1Okdh9onVHewnoLtoCF3afpVifXbzyRZme4=;
 b=3yl9zCoSqqVfXKFqVjK2qyYdRHD4gFgpM0rwg/iPAoRJud5z5A23hX4eMmUUMw45osZaukxdy
 /iP/nOtF1Q/DnCFck/mLEjZwM2Zj0TNqiv4EXfy2pftRWfYESyuQdaB
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In-child fixture teardown currently runs only when a test returns
normally or fails a harness assertion. Tests or shared helper libraries
that terminate early via exit() skip fixture teardown.

Introduce an exit helper in the base kselftest header backed by a weak
function pointer. When a test runs under the selftest harness, the
harness registers its exit callback so that calling the helper runs the
active fixture teardown before exiting. When a test does not use the
harness, the callback remains unset and the helper falls back directly
to exit().

Add harness selftest cases verifying that exiting via the helper runs
fixture teardown in the test process and does not run it from a forked
child.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/kselftest.h                | 21 +++++++++++++++++
 tools/testing/selftests/kselftest_harness.h        |  8 +++++++
 .../selftests/kselftest_harness/harness-selftest.c | 18 +++++++++++++++
 .../kselftest_harness/harness-selftest.expected    | 26 +++++++++++++++++-----
 4 files changed, 67 insertions(+), 6 deletions(-)

diff --git a/tools/testing/selftests/kselftest.h b/tools/testing/selftests/kselftest.h
index 09f799605001f..093f6c2648f4e 100644
--- a/tools/testing/selftests/kselftest.h
+++ b/tools/testing/selftests/kselftest.h
@@ -373,6 +373,27 @@ void ksft_test_result_code(int exit_code, const char *test_name,
 		break;						\
 	} } while (0)
 
+/*
+ * Set by kselftest_harness.h while a test is running so test_harness_exit()
+ * can invoke active fixture teardown before calling exit().
+ */
+void (*__test_harness_exit_fn)(int exit_code) __weak;
+
+/**
+ * test_harness_exit() - Exit a test, running harness teardown if harness active
+ * @exit_code: exit status to pass to exit()
+ *
+ * Use this function instead of plain exit() if your test or test library
+ * function may be used by a test that uses the kselftest harness to allow
+ * proper teardown of test fixtures.
+ */
+static inline __noreturn void test_harness_exit(int exit_code)
+{
+	if (__test_harness_exit_fn)
+		__test_harness_exit_fn(exit_code);
+	exit(exit_code);
+}
+
 static inline __noreturn void ksft_exit_pass(void)
 {
 	ksft_print_cnts();
diff --git a/tools/testing/selftests/kselftest_harness.h b/tools/testing/selftests/kselftest_harness.h
index b7351c0cd6bdb..6a94b13e8a816 100644
--- a/tools/testing/selftests/kselftest_harness.h
+++ b/tools/testing/selftests/kselftest_harness.h
@@ -948,6 +948,12 @@ static inline void __kselftest_teardown(void)
 		t->teardown_fn(false, t, t->self, t->variant);
 }
 
+static void __noreturn __test_harness_exit(int exit_code)
+{
+	__kselftest_teardown();
+	exit(exit_code);
+}
+
 static inline bool __test_passed(struct __test_metadata *metadata)
 {
 	return metadata->exit_code != KSFT_FAIL &&
@@ -1245,7 +1251,9 @@ static void __run_test(struct __fixture_metadata *f,
 		ksft_reset_state();
 
 		__kselftest_current_metadata = t;
+		__test_harness_exit_fn = __test_harness_exit;
 		t->fn(t, variant);
+		__test_harness_exit_fn = NULL;
 		__kselftest_current_metadata = NULL;
 
 		if (__test_passed(t) && (ksft_get_fail_cnt() || ksft_get_error_cnt())) {
diff --git a/tools/testing/selftests/kselftest_harness/harness-selftest.c b/tools/testing/selftests/kselftest_harness/harness-selftest.c
index 6b6f70cb1bc7f..c51484c8dd9b1 100644
--- a/tools/testing/selftests/kselftest_harness/harness-selftest.c
+++ b/tools/testing/selftests/kselftest_harness/harness-selftest.c
@@ -158,6 +158,24 @@ TEST(test_result_skip) {
 	ksft_test_result_skip("");
 }
 
+TEST_F(fixture, exit_fail) {
+	TH_LOG("before");
+	test_harness_exit(KSFT_FAIL);
+}
+
+TEST_F(fixture, child_exit) {
+	pid_t child;
+
+	TH_LOG("before");
+	fflush(stdout);
+	child = fork();
+	if (child == 0)
+		test_harness_exit(0);
+	ASSERT_GT(child, 0);
+	ASSERT_EQ(child, waitpid(child, NULL, 0));
+	TH_LOG("after");
+}
+
 int main(int argc, char **argv)
 {
 	/*
diff --git a/tools/testing/selftests/kselftest_harness/harness-selftest.expected b/tools/testing/selftests/kselftest_harness/harness-selftest.expected
index c0a68ec124f8f..3aa330ec01e30 100644
--- a/tools/testing/selftests/kselftest_harness/harness-selftest.expected
+++ b/tools/testing/selftests/kselftest_harness/harness-selftest.expected
@@ -1,6 +1,6 @@
 TAP version 13
-1..19
-# Starting 19 tests from 4 test cases.
+1..21
+# Starting 21 tests from 4 test cases.
 #  RUN           global.standalone_pass ...
 # harness-selftest.c:19:standalone_pass:before
 # harness-selftest.c:23:standalone_pass:after
@@ -80,19 +80,33 @@ not ok 16 fixture.fail
 # timeout: Test terminated by timeout
 #          FAIL  fixture.timeout
 not ok 17 fixture.timeout
+#  RUN           fixture.exit_fail ...
+# harness-selftest.c:53:exit_fail:setup
+# harness-selftest.c:162:exit_fail:before
+# harness-selftest.c:58:exit_fail:teardown same-process=1
+# exit_fail: Test failed
+#          FAIL  fixture.exit_fail
+not ok 18 fixture.exit_fail
+#  RUN           fixture.child_exit ...
+# harness-selftest.c:53:child_exit:setup
+# harness-selftest.c:169:child_exit:before
+# harness-selftest.c:176:child_exit:after
+# harness-selftest.c:58:child_exit:teardown same-process=1
+#            OK  fixture.child_exit
+ok 19 fixture.child_exit
 #  RUN           fixture_parent.pass ...
 # harness-selftest.c:87:pass:setup
 # harness-selftest.c:96:pass:before
 # harness-selftest.c:98:pass:after
 # harness-selftest.c:92:pass:teardown same-process=0
 #            OK  fixture_parent.pass
-ok 18 fixture_parent.pass
+ok 20 fixture_parent.pass
 #  RUN           fixture_setup_failure.pass ...
 # harness-selftest.c:106:pass:setup
 # harness-selftest.c:108:pass:Expected 0 (0) == 1 (1)
 # pass: Test terminated by assertion
 #          FAIL  fixture_setup_failure.pass
-not ok 19 fixture_setup_failure.pass
-# FAILED: 12 / 19 tests passed.
+not ok 21 fixture_setup_failure.pass
+# FAILED: 13 / 21 tests passed.
 # 1 skipped test(s) detected. Consider enabling relevant config options to improve coverage.
-# Totals: pass:9 fail:7 xfail:1 xpass:1 skip:1 error:0
+# Totals: pass:10 fail:8 xfail:1 xpass:1 skip:1 error:0

-- 
2.56.1.987.g2ec0ab4260-goog

