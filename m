From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:41 -0800
Subject: [PATCH v2 1/9] selftests: harness: Track current test metadata
 globally
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-1-fa01689bdf1a@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=8266;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=lyF2hPM9Bs/CH1qC0+RD2avWHDRgoTabwCw1ixwJ898=;
 b=zIELg7UCnIPWFx27NB6k0SzfFd6ludFW/ksqSxFkQ6gxsDNVRsh9lRSF9V1CPzx5kLWyU4JTl
 SubKhr42W90BAzGIOsbEk/i8NHWsc2B6h6DfnACrc5uwJO1X0RV74Jk
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Assertion, expectation, logging, and skip macros in the selftest harness
currently require a local test metadata pointer to be in scope. Because
of this, any helper function that wants to use those macros must accept
the test metadata pointer as a parameter and plumb it through every
intermediate call site.

Since each test executes in its own forked process and tests do not run
in parallel, there is at most one active test metadata object per
process. Store a pointer to the currently running test metadata in a
weak process-global symbol, initialize it in the forked test process
before invoking the test, and have the harness macros reference it
directly.

Using a weak symbol allows multi-translation-unit tests that include the
harness header to share the same pointer without duplicate symbol
errors, while keeping existing test and helper signatures intact for
backwards compatibility.

Also record the owning process ID after fixture setup completes and
extract a shared in-child teardown helper for assertion failures so that
forked children failing an assertion do not prematurely tear down the
parent test fixture.

Update the harness selftest helper to exercise assertions without
passing the test metadata pointer.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/kselftest.h                |  4 ++
 tools/testing/selftests/kselftest_harness.h        | 46 +++++++++++++++-------
 .../selftests/kselftest_harness/harness-selftest.c |  6 +--
 3 files changed, 38 insertions(+), 18 deletions(-)

diff --git a/tools/testing/selftests/kselftest.h b/tools/testing/selftests/kselftest.h
index ae18c491ae533..09f799605001f 100644
--- a/tools/testing/selftests/kselftest.h
+++ b/tools/testing/selftests/kselftest.h
@@ -101,6 +101,10 @@
 #define __maybe_unused __attribute__((__unused__))
 #endif
 
+#ifndef __weak
+#define __weak __attribute__((__weak__))
+#endif
+
 /* counters */
 struct ksft_count {
 	unsigned int ksft_pass;
diff --git a/tools/testing/selftests/kselftest_harness.h b/tools/testing/selftests/kselftest_harness.h
index 29a19bc870846..b7351c0cd6bdb 100644
--- a/tools/testing/selftests/kselftest_harness.h
+++ b/tools/testing/selftests/kselftest_harness.h
@@ -114,7 +114,8 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
 /* Unconditional logger for internal use. */
 #define __TH_LOG(fmt, ...) \
 		fprintf(TH_LOG_STREAM, "# %s:%d:%s:" fmt "\n", \
-			__FILE__, __LINE__, _metadata->name, ##__VA_ARGS__)
+			__FILE__, __LINE__, \
+			__kselftest_current_metadata->name, ##__VA_ARGS__)
 
 /**
  * SKIP()
@@ -131,14 +132,15 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
  * and runs "statement", which is usually "return" or "goto skip".
  */
 #define SKIP(statement, fmt, ...) do { \
-	snprintf(_metadata->results->reason, \
-		 sizeof(_metadata->results->reason), fmt, ##__VA_ARGS__); \
+	snprintf(__kselftest_current_metadata->results->reason, \
+		 sizeof(__kselftest_current_metadata->results->reason), \
+		 fmt, ##__VA_ARGS__); \
 	if (TH_LOG_ENABLED) { \
 		fprintf(TH_LOG_STREAM, "#      SKIP      %s\n", \
-			_metadata->results->reason); \
+			__kselftest_current_metadata->results->reason); \
 	} \
-	_metadata->exit_code = KSFT_SKIP; \
-	_metadata->trigger = 0; \
+	__kselftest_current_metadata->exit_code = KSFT_SKIP; \
+	__kselftest_current_metadata->trigger = 0; \
 	statement; \
 } while (0)
 
@@ -439,6 +441,7 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
 			if (_metadata->exit_code) \
 				_exit(0); \
 			*_metadata->no_teardown = false; \
+			_metadata->teardown_pid = getpid(); \
 			fixture_name##_##test_name(_metadata, self, variant->data); \
 			_metadata->teardown_fn(false, _metadata, self, variant->data); \
 			_exit(0); \
@@ -757,8 +760,8 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
  * return while still providing an optional block to the API consumer.
  */
 #define OPTIONAL_HANDLER(_assert) \
-	for (; _metadata->trigger; _metadata->trigger = \
-			__bail(_assert, _metadata))
+	for (; __kselftest_current_metadata->trigger; \
+	     __kselftest_current_metadata->trigger = __bail(_assert))
 
 #define is_signed_var(var)	(!!(((__typeof__(var))(-1)) < (__typeof__(var))1))
 
@@ -802,9 +805,9 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
 			break; \
 			} \
 		} \
-		_metadata->exit_code = KSFT_FAIL; \
+		__kselftest_current_metadata->exit_code = KSFT_FAIL; \
 		/* Ensure the optional handler is triggered */ \
-		_metadata->trigger = 1; \
+		__kselftest_current_metadata->trigger = 1; \
 	} \
 } while (0); OPTIONAL_HANDLER(_assert)
 
@@ -813,8 +816,8 @@ static inline void __kselftest_memset_safe(void *s, int c, size_t n)
 	const char *__seen = (_seen); \
 	if (!(strcmp(__exp, __seen) _t 0))  { \
 		__TH_LOG("Expected '%s' %s '%s'.", __exp, #_t, __seen); \
-		_metadata->exit_code = KSFT_FAIL; \
-		_metadata->trigger = 1; \
+		__kselftest_current_metadata->exit_code = KSFT_FAIL; \
+		__kselftest_current_metadata->trigger = 1; \
 	} \
 } while (0); OPTIONAL_HANDLER(_assert)
 
@@ -919,6 +922,7 @@ struct __test_metadata {
 	void (*fn)(struct __test_metadata *,
 		   struct __fixture_variant_metadata *);
 	pid_t pid;	/* pid of test when being run */
+	pid_t teardown_pid;	/* pid of process owning fixture teardown */
 	struct __fixture_metadata *fixture;
 	void (*teardown_fn)(bool in_parent, struct __test_metadata *_metadata,
 			    void *self, const void *variant);
@@ -934,6 +938,16 @@ struct __test_metadata {
 	struct __test_metadata *prev, *next;
 };
 
+struct __test_metadata *__kselftest_current_metadata __weak;
+
+static inline void __kselftest_teardown(void)
+{
+	struct __test_metadata *t = __kselftest_current_metadata;
+
+	if (t && t->teardown_fn && getpid() == t->teardown_pid)
+		t->teardown_fn(false, t, t->self, t->variant);
+}
+
 static inline bool __test_passed(struct __test_metadata *metadata)
 {
 	return metadata->exit_code != KSFT_FAIL &&
@@ -959,12 +973,11 @@ static inline void __register_xfail(struct __test_xfail *xf)
 	__LIST_APPEND(xf->variant->xfails, xf);
 }
 
-static inline int __bail(int for_realz, struct __test_metadata *t)
+static inline int __bail(int for_realz)
 {
 	/* if this is ASSERT, return immediately. */
 	if (for_realz) {
-		if (t->teardown_fn)
-			t->teardown_fn(false, t, t->self, t->variant);
+		__kselftest_teardown();
 		abort();
 	}
 	/* otherwise, end the for loop and continue. */
@@ -1209,6 +1222,7 @@ static void __run_test(struct __fixture_metadata *f,
 	t->trigger = 0;
 	t->aborted = false;
 	t->no_teardown = NULL;
+	t->teardown_pid = 0;
 	memset(t->results->reason, 0, sizeof(t->results->reason));
 
 	snprintf(test_name, sizeof(test_name), "%s%s%s.%s",
@@ -1230,7 +1244,9 @@ static void __run_test(struct __fixture_metadata *f,
 		/* Reset state inherited from the harness */
 		ksft_reset_state();
 
+		__kselftest_current_metadata = t;
 		t->fn(t, variant);
+		__kselftest_current_metadata = NULL;
 
 		if (__test_passed(t) && (ksft_get_fail_cnt() || ksft_get_error_cnt())) {
 			ksft_print_msg("Illegal usage of low-level ksft APIs in harness test\n");
diff --git a/tools/testing/selftests/kselftest_harness/harness-selftest.c b/tools/testing/selftests/kselftest_harness/harness-selftest.c
index 3e3033d2745a5..6b6f70cb1bc7f 100644
--- a/tools/testing/selftests/kselftest_harness/harness-selftest.c
+++ b/tools/testing/selftests/kselftest_harness/harness-selftest.c
@@ -10,7 +10,7 @@
 
 #include "kselftest_harness.h"
 
-static void test_helper(struct __test_metadata *_metadata)
+static void test_helper(void)
 {
 	ASSERT_EQ(0, 0);
 }
@@ -19,7 +19,7 @@ TEST(standalone_pass) {
 	TH_LOG("before");
 	ASSERT_EQ(0, 0);
 	EXPECT_EQ(0, 0);
-	test_helper(_metadata);
+	test_helper();
 	TH_LOG("after");
 }
 
@@ -61,7 +61,7 @@ FIXTURE_TEARDOWN(fixture) {
 TEST_F(fixture, pass) {
 	TH_LOG("before");
 	ASSERT_EQ(0, 0);
-	test_helper(_metadata);
+	test_helper();
 	standalone_pass(_metadata);
 	TH_LOG("after");
 }

-- 
2.56.1.987.g2ec0ab4260-goog

