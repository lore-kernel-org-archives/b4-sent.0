From: Carroll Guertin <cguertin@lattice-sys.com>
Subject: [PATCH 0/2] um: fail instead of hanging when the stub dies at
 start in seccomp mode
Date: Fri, 11 Dec 2026 09:59:46 -0800
Message-Id: <20261211-uml-seccomp-dead-stub-v1-0-2e4f85966eb1@lattice-sys.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABI6HGsC/yXMTQqDMBBA4avIrB1wQm3Bq4iLmEzaKfWHjBFBv
 HujLr/FezsoR2GFptgh8ioq05hBZQHuY8c3o/hsMJV5kiHCNPxQ2blpmNGz9ahL6pEeLzKVtyH
 UAXI7Rw6yXd+2u62p/7Jbzhkcxx9eWhk3eQAAAA==
X-Change-ID: 20261211-uml-seccomp-dead-stub-147120daff5f
To: Richard Weinberger <richard@nod.at>, 
 Anton Ivanov <anton.ivanov@cambridgegreys.com>, 
 Johannes Berg <johannes@sipsolutions.net>
Cc: Benjamin Berg <benjamin@sipsolutions.net>, 
 Cong Wang <xiyou.wangcong@gmail.com>, linux-um@lists.infradead.org, 
 Carroll Guertin <cguertin@lattice-sys.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797011990; l=2822;
 i=cguertin@lattice-sys.com; s=20261210; h=from:subject:message-id;
 bh=aB2BczxUEE4gPLz7Zgbkk2gIOtkPeBEuinC9cGlsd2M=;
 b=jA/bz/TA68sTftAfzNN1GqdVZC3pGGPYhszqhe1NbjbMbtqCi+UE4hxmFTDZ2czjCJ0N1dEMo
 SWNqpnggHJuBt4zTa2N9xXN7DOd3k5f61KihEPCblwyxJaZXANP7P22
X-Developer-Key: i=cguertin@lattice-sys.com; a=ed25519;
 pk=zuUN1EfRdGOhT9NGmmbpOspQGBTp0U4FuqDSCp7rU68=
X-Endpoint-Received: by B4 Relay for cguertin@lattice-sys.com/20261210 with auth_id=1829
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In seccomp mode, a stub that exits before it stops (for example
because the host refuses its execveat()) hangs UML: start_userspace()
waits on the futex with nothing left to wake it. ptrace mode fails
the same start with "Could not create userspace mm". Patch 2 makes
seccomp mode fail the same way.

Patch 1 fixes a use-after-free on that error path: the mm stays on
mm_list after it is freed. ptrace mode hits it today, and patch 2
would make seccomp mode hit it too, so it goes first.

Testing, on b3b75d4f18c4, x86_64, gcc 14, Linux 6.18 host, as an
unprivileged user. Reproducer: a launcher installs a seccomp filter
that answers EPERM to execveat() and then runs kunit.py, so every stub
exits with code 5 before it stops. KUnit config: KUNIT, KUNIT_TEST,
USERCOPY_KUNIT_TEST (75 tests; the four usercopy tests create a
userspace mm), with and without KASAN.

 - Without the series: in ptrace mode the four usercopy tests fail in
   under a second; in seccomp mode UML stops in the first of them
   until kunit.py's 120 s timeout. With KASAN, ptrace mode reports a
   slab-use-after-free write in init_new_context() into the freed
   mm_struct.
 - Patch 2 without patch 1: seccomp mode fails like ptrace mode, and
   KASAN reports the same use-after-free.
 - With the series: both modes fail the four tests in under a second,
   with no KASAN report. Without the filter, all 75 tests pass in both
   modes, with and without KASAN.
 - Each half of patch 2 alone: the return check alone still hangs.
   CLONE_PARENT_SETTID alone gets "Unexpectedly lost MM child!", but
   start_userspace() succeeds and the four tests pass on an mm whose
   stub is dead.

Not tested: CONFIG_SMP, a full userspace with init, 32-bit, clang.

Cong Wang's RFC "um: introduce pidfd_mmap()/pidfd_munmap() syscalls"
passes CLONE_PIDFD to this clone(). On the legacy clone() call it
returns the pidfd through the same argument as CLONE_PARENT_SETTID,
so if both land, one of them needs clone3().

Claude Code (model Claude Opus 5.5) found the cause of the hang, after
my own kernel-testing setup showed it in a test run of my previous UML
patch, and wrote both changes, their changelogs and the reproducer. I
reviewed the changes and the test logs.

---
Carroll Guertin (2):
      um: remove the mm from mm_list when init_new_context() fails
      um: fail start_userspace() when the stub dies in seccomp mode

 arch/um/kernel/skas/mmu.c       |  3 +++
 arch/um/os-Linux/internal.h     |  2 +-
 arch/um/os-Linux/skas/process.c | 23 ++++++++++++++++-------
 3 files changed, 20 insertions(+), 8 deletions(-)
---
base-commit: b3b75d4f18c4fe2f2be3cb718095483d46330808
change-id: 20261211-uml-seccomp-dead-stub-147120daff5f

Best regards,
--  
Carroll Guertin <cguertin@lattice-sys.com>

