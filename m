From: Ackerley Tng <ackerleytng@google.com>
Subject: [PATCH v2 0/9] selftests: harness: Provide global metadata pointer
 to allow clean teardown from selftest libraries
Date: Wed, 09 Dec 2026 08:38:40 -0800
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABCEGWsC/yXNQQrCMBBA0auUWTuQRAitVxEXMZ3YEU1kJrVK6
 d2Nunyb/1dQEiaFQ7eC0JOVS25wuw7iFPKFkMdmcMZ568yASrdUSStWCjKWJWOScseQ38tEQpj
 CEE3v997aHlrlIZT49TscT3/rfL5SrN8sbNsHWEYjFYMAAAA=
X-Change-ID: 20261209-selftest-teardown-from-anywhere-fa9c08636118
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=4440;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=8UruHmAMyFRZ+s6yDWO+6tK3MVR1agcg46AWouCSy3U=;
 b=97L0qzEa6QgGeeAmAj9y1pMO4yBkCNn+ZjJ0nujVkjA9XuPuwK/YW5+te90sheirK/8fMMrqU
 QAsdtYYAZqPDjgS3sPr22NUSjnbgwH/0/ma5qn9vXuipUSEFy1xWcC6
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

In an earlier RFC [1], I proposed having the kselftest harness expose a
global pointer to the current test's _metadata so KVM selftests could run
fixture teardown when an assertion fails inside shared library code.

In that discussion, Kees welcomed tracking _metadata globally to avoid
having to pass it down into deep helper functions [2].

Since the kselftest harness runs each test sequentially in its own forked
process, there is at most one active _metadata per process. Tracking it in
a weak process-global pointer allows ASSERT_*(), EXPECT_*(), TH_LOG(), and
SKIP() to work from any helper function or thread without needing _metadata
in scope.

To allow clean fixture teardown on early exits from anywhere, this series
also adds test_harness_exit() in kselftest.h, backed by a weak hook
registered by kselftest_harness.h while a test is running. Tests that do
not use the harness leave the hook unset and fall back directly to exit().
Because forked children should not tear down the parent test's fixture, the
harness also records the owning PID after fixture setup completes.

In v2, I removed some earlier refactoring that was orthogonal. In v2,
test_harness_exit() is provided so callers don't have to know about test
metadata at all. The struct __test_metadata details stay within
kselftest_harness.h.

In the RFC, Sean was opposed to special-casing KVM selftests in the common
harness [3]. This version does more cleanup to seal in the global-ness of
test metadata. :)

The cleanups in futex and binderfs selftests are kind of necessary to
remove a warning on -Wall about a now-unused symbol, and act as an
illustration of further cleanups that are possible.

Existing test and helper signatures remain unchanged for backwards
compatibility.

If people like this, I could (get AI to) do more cleanup across other
selftests.

[1] https://lore.kernel.org/all/20260414-selftest-global-metadata-v1-0-fd223922bc57@google.com/
[2] https://lore.kernel.org/all/202605121800.46695B565@keescook/
[3] https://lore.kernel.org/all/ag3LYxmbqD3EWfrJ@google.com/

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
Ackerley Tng (9):
      selftests: harness: Track current test metadata globally
      selftests: binderfs: Drop test metadata plumbing
      selftests: futex: Drop test metadata plumbing
      selftests: harness: Add test_harness_exit() helper
      selftests: kselftest: Run harness teardown on ksft_exit_*()
      selftests: KVM: Run harness teardown on assertion failure
      selftests: vfio: Run harness teardown on assertion failure
      selftests: net: af_unix: Run fixture teardown on early XFAIL exit
      selftests: nfsd: Run fixture teardown on fatal helper exit

 .../selftests/filesystems/binderfs/binderfs_test.c | 27 ++++-----
 .../selftests/futex/functional/futex_numa_mpol.c   | 26 ++++-----
 .../selftests/futex/functional/futex_priv_hash.c   | 50 ++++++++--------
 .../selftests/futex/functional/futex_requeue.c     | 12 ++--
 .../selftests/futex/functional/futex_requeue_pi.c  | 18 ++----
 .../functional/futex_requeue_pi_mismatched_ops.c   |  4 +-
 .../functional/futex_requeue_pi_signal_restart.c   |  5 +-
 .../selftests/futex/functional/futex_wait.c        |  5 --
 .../functional/futex_wait_private_mapped_file.c    |  3 +-
 .../futex/functional/futex_wait_timeout.c          |  3 +-
 .../functional/futex_wait_uninitialized_heap.c     |  3 +-
 .../selftests/futex/functional/futex_waitv.c       |  5 +-
 .../selftests/futex/functional/robust_list.c       | 68 +++++-----------------
 .../testing/selftests/futex/include/futex_thread.h |  7 +--
 tools/testing/selftests/kselftest.h                | 37 ++++++++++--
 tools/testing/selftests/kselftest_harness.h        | 54 ++++++++++++-----
 .../selftests/kselftest_harness/harness-selftest.c | 24 +++++++-
 .../kselftest_harness/harness-selftest.expected    | 26 +++++++--
 tools/testing/selftests/kvm/lib/assert.c           |  4 +-
 .../testing/selftests/net/af_unix/unix_connreset.c |  2 +-
 .../testing/selftests/nfsd/nfsd_netlink_listener.c |  2 +-
 .../selftests/vfio/lib/include/libvfio/assert.h    |  2 +-
 22 files changed, 201 insertions(+), 186 deletions(-)
---
base-commit: b83b037f934ea2bca81cc159e11e6814bb435ac7
change-id: 20261209-selftest-teardown-from-anywhere-fa9c08636118

Best regards,
--  
Ackerley Tng <ackerleytng@google.com>

