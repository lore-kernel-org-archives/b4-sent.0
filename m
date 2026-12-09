From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:45 -0800
Subject: [PATCH v2 5/9] selftests: kselftest: Run harness teardown on
 ksft_exit_*()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-5-fa01689bdf1a@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=2213;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=2fNsBNPcdJUCaJ1nrZzLqC/2AD9x3Dk3TUPV7/+0h7M=;
 b=/G+Mq6lG0hpYqvw7Z2XY7A113H7M4FbIiyFNWNWbLJvDvwVd7TOgzSxC/eCSlenPLCV75ADat
 /USqfOpuojbAFvuySTLDGkbv08NioBw4Idgy1rFaU4wYpFo+mRGV5UX
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some harness tests call the low-level kselftest exit helpers inside
fixture test bodies or requirement checks. Calling exit() directly from
those helpers bypasses in-child fixture teardown.

Route the low-level exit helpers through the harness exit helper so
that active fixture teardown runs when a test is executing under the
selftest harness, while non-harness tests continue to exit directly.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/kselftest.h | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/tools/testing/selftests/kselftest.h b/tools/testing/selftests/kselftest.h
index 093f6c2648f4e..3428c2543f127 100644
--- a/tools/testing/selftests/kselftest.h
+++ b/tools/testing/selftests/kselftest.h
@@ -397,13 +397,13 @@ static inline __noreturn void test_harness_exit(int exit_code)
 static inline __noreturn void ksft_exit_pass(void)
 {
 	ksft_print_cnts();
-	exit(KSFT_PASS);
+	test_harness_exit(KSFT_PASS);
 }
 
 static inline __noreturn void ksft_exit_fail(void)
 {
 	ksft_print_cnts();
-	exit(KSFT_FAIL);
+	test_harness_exit(KSFT_FAIL);
 }
 
 /**
@@ -440,7 +440,7 @@ static inline __noreturn __printf(1, 2) void ksft_exit_fail_msg(const char *msg,
 	va_end(args);
 
 	ksft_print_cnts();
-	exit(KSFT_FAIL);
+	test_harness_exit(KSFT_FAIL);
 }
 
 static inline __noreturn void ksft_exit_fail_perror(const char *msg)
@@ -451,13 +451,13 @@ static inline __noreturn void ksft_exit_fail_perror(const char *msg)
 static inline __noreturn void ksft_exit_xfail(void)
 {
 	ksft_print_cnts();
-	exit(KSFT_XFAIL);
+	test_harness_exit(KSFT_XFAIL);
 }
 
 static inline __noreturn void ksft_exit_xpass(void)
 {
 	ksft_print_cnts();
-	exit(KSFT_XPASS);
+	test_harness_exit(KSFT_XPASS);
 }
 
 static inline __noreturn __printf(1, 2) void ksft_exit_skip(const char *msg, ...)
@@ -486,7 +486,7 @@ static inline __noreturn __printf(1, 2) void ksft_exit_skip(const char *msg, ...
 	}
 	if (ksft_test_num())
 		ksft_print_cnts();
-	exit(KSFT_SKIP);
+	test_harness_exit(KSFT_SKIP);
 }
 
 static inline int ksft_min_kernel_version(unsigned int min_major,

-- 
2.56.1.987.g2ec0ab4260-goog

