From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:46 -0800
Subject: [PATCH v2 6/9] selftests: KVM: Run harness teardown on assertion
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-6-fa01689bdf1a@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=1646;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=Q9iYXOj6N7lcGAXi3yhbRxe4i2M8ckqmrMlSiUukyD0=;
 b=SmMvkfoKYkqlzR8mEVNeeVA7aDcuoLCJ06QF8QRe2NPtpCNSPA4xSt2hHXvpV8FwuEy4tvgpu
 2iD4iCvgMGjA1WvvJOhI13DDZ6Hr5N8MH79kHT3ixSJzFSB98rbc798
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM selftests that use the kselftest harness currently skip fixture
teardown when a KVM assertion fails because the assertion handler exits
directly via exit(). As an example, an assertion failure in
guest_memfd_conversions_test.c skips fixture teardown and does not free
the VM through its teardown path.

Use the harness exit helper so that tests linked with the kselftest
harness run their active fixture teardown before exiting, while
standalone KVM selftests continue to exit directly.

Verified with a minimal harness test linked against KVM's assert object:

  FIXTURE(kvm_teardown) {};
  FIXTURE_SETUP(kvm_teardown) {}
  FIXTURE_TEARDOWN(kvm_teardown) { printf("FIXTURE_TEARDOWN ran\n"); }
  TEST_F(kvm_teardown, assert_fail) { TEST_ASSERT(false, "forced"); }
  TEST_HARNESS_MAIN

With this change, "FIXTURE_TEARDOWN ran" is printed right after the
assertion failure output before the harness reports the test failure.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/kvm/lib/assert.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/tools/testing/selftests/kvm/lib/assert.c b/tools/testing/selftests/kvm/lib/assert.c
index 3e353ac39eeb7..79b6dfb103be6 100644
--- a/tools/testing/selftests/kvm/lib/assert.c
+++ b/tools/testing/selftests/kvm/lib/assert.c
@@ -89,9 +89,9 @@ test_assert(bool exp, const char *exp_str,
 
 		if (errno == EACCES) {
 			print_skip("Access denied - Exiting");
-			exit(KSFT_SKIP);
+			test_harness_exit(KSFT_SKIP);
 		}
-		exit(254);
+		test_harness_exit(254);
 	}
 
 	return;

-- 
2.56.1.987.g2ec0ab4260-goog

