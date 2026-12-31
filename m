From: Alexander Arnold <alexanderjarnold@icloud.com>
Date: Thu, 31 Dec 2026 00:35:55 +0000
Subject: [PATCH RFC 3/3] selftests/sud, docs: add
 PR_SYS_DISPATCH_TRAMPOLINE_ON tests and docs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-sud-trampoline-v1-3-450f07bf57c2@icloud.com>
References: <20261231-sud-trampoline-v1-0-450f07bf57c2@icloud.com>
In-Reply-To: <20261231-sud-trampoline-v1-0-450f07bf57c2@icloud.com>
To: Gabriel Krisman Bertazi <krisman@suse.de>, 
 Thomas Gleixner <tglx@kernel.org>, Andy Lutomirski <luto@kernel.org>, 
 Borislav Petkov <bp@alien8.de>, Peter Zijlstra <peterz@infradead.org>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: Ingo Molnar <mingo@redhat.com>, 
 Dave Hansen <dave.hansen@linux.intel.com>, "H. Peter Anvin" <hpa@zytor.com>, 
 Kees Cook <kees@kernel.org>, Oleg Nesterov <oleg@redhat.com>, 
 Elizabeth Figura <zfigura@codeweavers.com>, 
 Paul Gofman <pgofman@codeweavers.com>, x86@kernel.org, 
 linux-kernel@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 linux-doc@vger.kernel.org, Alexander Arnold <alexanderjarnold@icloud.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798677352; l=21662;
 i=alexanderjarnold@icloud.com; h=from:subject:message-id;
 bh=CNhW56FmVD6U8DK7ZvPXjYQvImLBZNA3Nes66A8wMfQ=;
 b=csbweoQ79LDCWesnJoNXe3Tnwf+mnWzjpZvTd8Hd0L9Nhm1ah7p76ehejnSCgTJv4864wbY7D
 LxpTduH96VeDEhouUaBsD+hHxxX2lQJmIzn5JM2EximQKv5vlBiS+IS
X-Developer-Key: i=alexanderjarnold@icloud.com; a=ed25519;
 pk=tzFBo81ORhridbhPGaRQw86eHYpxfRuXgYGoQB1JCKQ=
X-Endpoint-Received: by B4 Relay for alexanderjarnold@icloud.com/default with auth_id=2056
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add kselftest coverage in sud_test.c for PR_SYS_DISPATCH_TRAMPOLINE_ON:
- trampoline_bad_param: validates NULL/unmapped control blocks, non-zero
  reserved fields, invalid flags, NULL-page/non-canonical trampoline_rip,
  bad selector_ptr, and range overflow checks.
- trampoline_ptrace_config: verifies legacy 32-byte GET/SET returns
  -EOPNOTSUPP / -EINVAL while trampoline mode is active, and verifies
  48-byte struct ptrace_sud_config_v2 CRIU checkpoint, disarm, and
  restore round-trip with live trampoline dispatch in the tracee.
- trampoline_fork_reset: verifies fork() clears trampoline state in the
  child.
- trampoline_dispatch_and_return (x86-64): verifies zero-SIGSYS SYSRETQ
  dispatch, selector auto-ALLOW on arrival, RAX/RCX ABI, and live XMM0
  preservation across kernel entry/exit.
- trampoline_async_signal_no_restart (x86-64): verifies pending
  SA_RESTART SIGALRM signals during RAX == -512 (-ERESTARTSYS) do not
  rewind trampoline_rip by 2 bytes.
- trampoline_ptrace_syscall_no_spurious_exit (x86-64): verifies
  PTRACE_SYSCALL with PTRACE_O_TRACESYSGOOD receives zero unpaired
  syscall-exit stops for trampoline-dispatched syscalls.

All new tests probe support first and cleanly SKIP on older kernels,
architectures without trampoline support, or x86-64 tasks with CET User
Shadow Stack enabled.

Also document PR_SYS_DISPATCH_TRAMPOLINE_ON, struct
syscall_user_dispatch_trampoline, struct ptrace_sud_config_v2, x86-64
SYSRETQ register semantics, and fork()/execve() reset in
Documentation/admin-guide/syscall-user-dispatch.rst.

Signed-off-by: Alexander Arnold <alexanderjarnold@icloud.com>
---
 .../admin-guide/syscall-user-dispatch.rst          |  50 +-
 .../selftests/syscall_user_dispatch/sud_test.c     | 503 +++++++++++++++++++++
 2 files changed, 552 insertions(+), 1 deletion(-)

diff --git a/Documentation/admin-guide/syscall-user-dispatch.rst b/Documentation/admin-guide/syscall-user-dispatch.rst
index c1768d9e8..968eb088c 100644
--- a/Documentation/admin-guide/syscall-user-dispatch.rst
+++ b/Documentation/admin-guide/syscall-user-dispatch.rst
@@ -82,6 +82,54 @@ Additionally, a tasks syscall user dispatch configuration can be peeked
 and poked via the PTRACE_(GET|SET)_SYSCALL_USER_DISPATCH_CONFIG ptrace
 requests. This is useful for checkpoint/restart software.
 
+Zero-SIGSYS Trampoline Dispatch (PR_SYS_DISPATCH_TRAMPOLINE_ON)
+---------------------------------------------------------------
+
+On supported architectures (currently x86-64), a thread can opt into
+zero-SIGSYS trampoline dispatch by passing ``PR_SYS_DISPATCH_TRAMPOLINE_ON``
+(3) as ``<op>`` and a pointer to a per-thread
+``struct syscall_user_dispatch_trampoline`` control block as ``[selector]``::
+
+  struct syscall_user_dispatch_trampoline {
+      __u64 flags;           /* PR_SYS_DISPATCH_EXCLUSIVE_ON or INCLUSIVE_ON */
+      __u64 selector_ptr;    /* Userspace per-thread selector byte */
+      __u64 saved_rip;       /* Written by kernel: return PC (syscall + 2) */
+      __u64 saved_rflags;    /* Written by kernel: saved RFLAGS */
+      __u64 trampoline_rip;  /* Canonical userspace trampoline address */
+      __u64 reserved;        /* Must be 0 */
+  };
+
+``flags`` selects whether ``[<offset>, <offset>+<length>)`` is evaluated as an
+exclusive or inclusive memory region.  ``reserved`` must be zero.  On
+architectures without trampoline support, or on x86-64 when Intel CET User
+Shadow Stack (SHSTK) is active, registration returns ``-EOPNOTSUPP``.
+
+When a blocked native 64-bit syscall traps on x86-64 with ``TF`` and ``RF``
+clear and standard 64-bit user ``CS``/``SS`` segments:
+
+- The kernel rolls back ``orig_ax`` into ``RAX`` and clears ``orig_ax`` to
+  ``-1`` so pending asynchronous signals cannot trigger Linux syscall restart
+  rewinding on ``trampoline_rip``.
+- The kernel writes the exact return ``RIP`` (``syscall + 2``) and ``RFLAGS``
+  into ``saved_rip`` and ``saved_rflags``, and sets
+  ``*selector_ptr = SYSCALL_DISPATCH_FILTER_ALLOW``.
+- The kernel redirects ``RIP`` and ``RCX`` to ``trampoline_rip`` with
+  ``R11 = saved_rflags`` and returns directly via hardware ``SYSRETQ`` without
+  constructing a ``SIGSYS`` frame or clearing FPU/AVX/AVX-512 register state.
+
+If any hardware ``SYSRETQ`` precondition is not met (for example single-step
+``TF``/``RF``, 32-bit compat syscalls, or CET SHSTK enabled after
+registration), the kernel transparently falls back to standard ``SIGSYS``
+delivery.
+
+Legacy 32-byte ``PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG`` rejects
+``PR_SYS_DISPATCH_TRAMPOLINE_ON`` with ``-EINVAL``, and 32-byte
+``PTRACE_GET_SYSCALL_USER_DISPATCH_CONFIG`` returns ``-EOPNOTSUPP`` while
+trampoline mode is active on the tracee.  Checkpoint/restore tools such as
+CRIU may pass ``sizeof(struct ptrace_sud_config_v2)`` (48 bytes, adding
+``trampoline_tls`` and ``trampoline_rip``) to both ptrace requests to inspect
+and restore ``PR_SYS_DISPATCH_TRAMPOLINE_ON`` state directly.
+
 Security Notes
 --------------
 
@@ -96,4 +144,4 @@ address and modify the selector value.  If the use case requires any
 kind of security sandboxing, Seccomp should be used instead.
 
 Any fork or exec of the existing process resets the mechanism to
-PR_SYS_DISPATCH_OFF.
+PR_SYS_DISPATCH_OFF and clears any registered trampoline control block.
diff --git a/tools/testing/selftests/syscall_user_dispatch/sud_test.c b/tools/testing/selftests/syscall_user_dispatch/sud_test.c
index b855c6000..f6907e9f4 100644
--- a/tools/testing/selftests/syscall_user_dispatch/sud_test.c
+++ b/tools/testing/selftests/syscall_user_dispatch/sud_test.c
@@ -6,12 +6,19 @@
  */
 
 #define _GNU_SOURCE
+#include <linux/types.h>
 #include <sys/prctl.h>
+#include <sys/ptrace.h>
 #include <sys/sysinfo.h>
 #include <sys/syscall.h>
+#include <sys/time.h>
+#include <sys/user.h>
+#include <sys/wait.h>
 #include <signal.h>
 #include <stdbool.h>
+#include <stdint.h>
 #include <stdlib.h>
+#include <unistd.h>
 
 #include <asm/unistd.h>
 #include "kselftest_harness.h"
@@ -28,6 +35,40 @@
 # define PR_SYS_DISPATCH_INCLUSIVE_ON	2
 #endif
 
+#ifndef PR_SYS_DISPATCH_TRAMPOLINE_ON
+# define PR_SYS_DISPATCH_TRAMPOLINE_ON	3
+
+struct syscall_user_dispatch_trampoline {
+	__u64 flags;
+	__u64 selector_ptr;
+	__u64 saved_rip;
+	__u64 saved_rflags;
+	__u64 trampoline_rip;
+	__u64 reserved;
+};
+#endif
+
+#ifndef PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG
+# define PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG	0x4210
+# define PTRACE_GET_SYSCALL_USER_DISPATCH_CONFIG	0x4211
+#endif
+
+struct sud_ptrace_config {
+	__u64 mode;
+	__u64 selector;
+	__u64 offset;
+	__u64 len;
+};
+
+struct sud_ptrace_config_v2 {
+	__u64 mode;
+	__u64 selector;
+	__u64 offset;
+	__u64 len;
+	__u64 trampoline_tls;
+	__u64 trampoline_rip;
+};
+
 #ifndef SYS_USER_DISPATCH
 # define SYS_USER_DISPATCH	2
 #endif
@@ -377,4 +418,466 @@ TEST(dispatch_range)
 	SYSCALL_DISPATCH_OFF(glob_sel);
 }
 
+static bool probe_trampoline_support(struct __test_metadata *_metadata,
+				     unsigned long tramp_rip)
+{
+	struct syscall_user_dispatch_trampoline cfg = {
+		.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON,
+		.selector_ptr = (uintptr_t)&glob_sel,
+		.trampoline_rip = tramp_rip,
+	};
+	int ret;
+
+	SYSCALL_DISPATCH_OFF(glob_sel);
+	ret = prctl(PR_SET_SYSCALL_USER_DISPATCH,
+		    PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg);
+	if (ret != 0) {
+		if (errno == EINVAL || errno == EOPNOTSUPP) {
+			SKIP(return false,
+			     "Kernel or CPU mode does not support PR_SYS_DISPATCH_TRAMPOLINE_ON (errno=%d)",
+			     errno);
+		}
+		ASSERT_EQ(0, ret);
+	}
+
+	EXPECT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_OFF, 0, 0, 0));
+	return true;
+}
+
+TEST(trampoline_bad_param)
+{
+	struct syscall_user_dispatch_trampoline cfg;
+	unsigned long valid_rip = (uintptr_t)&setup_sigsys_handler;
+	char sel = SYSCALL_DISPATCH_FILTER_ALLOW;
+
+	if (!probe_trampoline_support(_metadata, valid_rip))
+		return;
+
+	/* NULL or unmapped control block */
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, NULL, EFAULT);
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, (void *)-1, EFAULT);
+
+	/* Non-zero reserved field */
+	memset(&cfg, 0, sizeof(cfg));
+	cfg.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+	cfg.selector_ptr = (uintptr_t)&sel;
+	cfg.trampoline_rip = valid_rip;
+	cfg.reserved = 1;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EINVAL);
+
+	/* Invalid flags */
+	cfg.reserved = 0;
+	cfg.flags = PR_SYS_DISPATCH_OFF;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EINVAL);
+	cfg.flags = PR_SYS_DISPATCH_TRAMPOLINE_ON;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EINVAL);
+
+	/* Missing selector_ptr or trampoline_rip */
+	cfg.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+	cfg.selector_ptr = 0;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EINVAL);
+	cfg.selector_ptr = (uintptr_t)&sel;
+	cfg.trampoline_rip = 0;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EINVAL);
+
+	/* NULL-page and non-canonical / kernel trampoline_rip */
+	cfg.trampoline_rip = 0x100;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EFAULT);
+	cfg.trampoline_rip = ~0ULL;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EFAULT);
+
+	/* Invalid selector_ptr address */
+	cfg.trampoline_rip = valid_rip;
+	cfg.selector_ptr = ~0ULL;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg, EFAULT);
+
+	/* Bad range bounds under EXCLUSIVE and INCLUSIVE modes */
+	cfg.selector_ptr = (uintptr_t)&sel;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 1, -1L, &cfg, EINVAL);
+	cfg.flags = PR_SYS_DISPATCH_INCLUSIVE_ON;
+	prctl_invalid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 1, 0, &cfg, EINVAL);
+
+	/* Valid registration followed by clean disarm */
+	cfg.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+	prctl_valid(_metadata, PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg);
+	prctl_valid(_metadata, PR_SYS_DISPATCH_OFF, 0, 0, NULL);
+}
+
+#ifdef __x86_64__
+struct syscall_user_dispatch_trampoline tramp_cb;
+unsigned long tramp_hits;
+unsigned long tramp_seen_rax;
+unsigned long tramp_seen_rcx;
+unsigned char tramp_seen_sel;
+static sig_atomic_t tramp_sigalrm_hits;
+
+static void handle_tramp_sigalrm(int sig)
+{
+	(void)sig;
+	SYSCALL_DISPATCH_OFF(glob_sel);
+	tramp_sigalrm_hits++;
+}
+
+static __attribute__((naked)) void sud_test_trampoline(void)
+{
+	__asm__ volatile("incq tramp_hits(%rip)\n\t"
+			 "movq %rax, tramp_seen_rax(%rip)\n\t"
+			 "movq %rcx, tramp_seen_rcx(%rip)\n\t"
+			 "movq tramp_cb+8(%rip), %rcx\n\t"
+			 "movzbl (%rcx), %eax\n\t"
+			 "movb %al, tramp_seen_sel(%rip)\n\t"
+			 "movb $1, (%rcx)\n\t"
+			 "movq tramp_cb+16(%rip), %rcx\n\t"
+			 "movq tramp_cb+24(%rip), %r11\n\t"
+			 "movl $0x1337c0de, %eax\n\t"
+			 "jmp *%rcx\n\t");
+}
+#endif
+
+TEST(trampoline_ptrace_config)
+{
+#ifdef __x86_64__
+	unsigned long valid_rip = (uintptr_t)&sud_test_trampoline;
+#else
+	unsigned long valid_rip = (uintptr_t)&setup_sigsys_handler;
+#endif
+	struct sud_ptrace_config pcfg;
+	struct sud_ptrace_config_v2 pcfg2, saved2;
+	pid_t pid;
+	int status;
+	long ret;
+
+	if (!probe_trampoline_support(_metadata, valid_rip))
+		return;
+
+	pid = fork();
+	ASSERT_GE(pid, 0);
+
+	if (pid == 0) {
+#ifdef __x86_64__
+		struct syscall_user_dispatch_trampoline *cb = &tramp_cb;
+		unsigned long sret;
+#else
+		struct syscall_user_dispatch_trampoline local_cb;
+		struct syscall_user_dispatch_trampoline *cb = &local_cb;
+#endif
+
+		memset(cb, 0, sizeof(*cb));
+		cb->flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+		cb->selector_ptr = (uintptr_t)&glob_sel;
+		cb->trampoline_rip = valid_rip;
+
+		SYSCALL_DISPATCH_OFF(glob_sel);
+		if (ptrace(PTRACE_TRACEME, 0, NULL, NULL) != 0)
+			_exit(2);
+		if (prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			  PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, cb) != 0)
+			_exit(3);
+		raise(SIGSTOP);
+
+#ifdef __x86_64__
+		/* Verify CRIU-restored trampoline actually dispatches */
+		tramp_hits = 0;
+		SYSCALL_DISPATCH_ON(glob_sel);
+		__asm__ volatile("syscall\n\t"
+				 : "=a"(sret)
+				 : "a"((unsigned long)MAGIC_SYSCALL_1)
+				 : "rcx", "r11", "memory");
+		SYSCALL_DISPATCH_OFF(glob_sel);
+		if (sret != 0x1337c0deUL || tramp_hits != 1)
+			_exit(4);
+#endif
+		_exit(0);
+	}
+
+	ASSERT_EQ(pid, waitpid(pid, &status, 0));
+	ASSERT_TRUE(WIFSTOPPED(status));
+
+	/* Legacy 32-byte GET_CONFIG must fail with -EOPNOTSUPP */
+	memset(&pcfg, 0, sizeof(pcfg));
+	errno = 0;
+	ret = ptrace(PTRACE_GET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+		     (void *)sizeof(pcfg), &pcfg);
+	EXPECT_EQ(-1, ret);
+	EXPECT_EQ(EOPNOTSUPP, errno);
+
+	/* Legacy 32-byte SET_CONFIG must reject TRAMPOLINE_ON with -EINVAL */
+	memset(&pcfg, 0, sizeof(pcfg));
+	pcfg.mode = PR_SYS_DISPATCH_TRAMPOLINE_ON;
+	errno = 0;
+	ret = ptrace(PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+		     (void *)sizeof(pcfg), &pcfg);
+	EXPECT_EQ(-1, ret);
+	EXPECT_EQ(EINVAL, errno);
+
+	/* Extended 48-byte GET_CONFIG returns full trampoline metadata */
+	memset(&saved2, 0, sizeof(saved2));
+	ret = ptrace(PTRACE_GET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+		     (void *)sizeof(saved2), &saved2);
+	ASSERT_EQ(0, ret);
+	EXPECT_EQ((__u64)PR_SYS_DISPATCH_TRAMPOLINE_ON, saved2.mode);
+	EXPECT_EQ((uintptr_t)&glob_sel, saved2.selector);
+	EXPECT_EQ(valid_rip, saved2.trampoline_rip);
+	EXPECT_NE(0ULL, saved2.trampoline_tls);
+
+	/* Disarm via v2 SET_CONFIG, verify OFF, then restore via v2 SET_CONFIG */
+	memset(&pcfg2, 0, sizeof(pcfg2));
+	pcfg2.mode = PR_SYS_DISPATCH_OFF;
+	ASSERT_EQ(0, ptrace(PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+			    (void *)sizeof(pcfg2), &pcfg2));
+
+	memset(&pcfg2, 0, sizeof(pcfg2));
+	ASSERT_EQ(0, ptrace(PTRACE_GET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+			    (void *)sizeof(pcfg2), &pcfg2));
+	EXPECT_EQ((__u64)PR_SYS_DISPATCH_OFF, pcfg2.mode);
+	EXPECT_EQ(0ULL, pcfg2.trampoline_tls);
+	EXPECT_EQ(0ULL, pcfg2.trampoline_rip);
+
+	/* Restore saved trampoline state (CRIU restore flow) */
+	ASSERT_EQ(0, ptrace(PTRACE_SET_SYSCALL_USER_DISPATCH_CONFIG, pid,
+			    (void *)sizeof(saved2), &saved2));
+
+	ptrace(PTRACE_CONT, pid, NULL, NULL);
+	ASSERT_EQ(pid, waitpid(pid, &status, 0));
+	EXPECT_TRUE(WIFEXITED(status));
+	EXPECT_EQ(0, WEXITSTATUS(status));
+}
+
+TEST(trampoline_fork_reset)
+{
+	unsigned long valid_rip = (uintptr_t)&setup_sigsys_handler;
+	struct syscall_user_dispatch_trampoline cfg = {
+		.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON,
+		.selector_ptr = (uintptr_t)&glob_sel,
+		.trampoline_rip = valid_rip,
+	};
+	pid_t pid;
+	int status;
+
+	if (!probe_trampoline_support(_metadata, valid_rip))
+		return;
+
+	SYSCALL_DISPATCH_OFF(glob_sel);
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &cfg));
+
+	pid = fork();
+	ASSERT_GE(pid, 0);
+
+	if (pid == 0) {
+		struct sysinfo info;
+
+		/* Child must not inherit trampoline SUD after fork() */
+		SYSCALL_DISPATCH_ON(glob_sel);
+		if (syscall(__NR_sysinfo, &info) != 0)
+			_exit(1);
+		_exit(0);
+	}
+
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_OFF, 0, 0, 0));
+	ASSERT_EQ(pid, waitpid(pid, &status, 0));
+	EXPECT_TRUE(WIFEXITED(status));
+	EXPECT_EQ(0, WEXITSTATUS(status));
+}
+
+#ifdef __x86_64__
+TEST(trampoline_dispatch_and_return)
+{
+	uint64_t xmm_in[2] = { 0x1122334455667788ULL, 0x99aabbccddeeff00ULL };
+	uint64_t xmm_out[2] = { 0, 0 };
+	unsigned long ret;
+
+	if (!probe_trampoline_support(_metadata, (uintptr_t)&sud_test_trampoline))
+		return;
+
+	memset(&tramp_cb, 0, sizeof(tramp_cb));
+	tramp_cb.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+	tramp_cb.selector_ptr = (uintptr_t)&glob_sel;
+	tramp_cb.trampoline_rip = (uintptr_t)&sud_test_trampoline;
+	tramp_hits = 0;
+	tramp_seen_rax = 0;
+	tramp_seen_rcx = 0;
+	tramp_seen_sel = 0xff;
+
+	SYSCALL_DISPATCH_OFF(glob_sel);
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &tramp_cb));
+
+	/* Allowed syscall bypasses trampoline */
+	EXPECT_EQ(-1, syscall(MAGIC_SYSCALL_1));
+	EXPECT_EQ(0UL, tramp_hits);
+
+	/* Blocked syscall lands at trampoline with live XMM0 preserved */
+	SYSCALL_DISPATCH_ON(glob_sel);
+	__asm__ volatile("movdqu (%[in]), %%xmm0\n\t"
+			 "syscall\n\t"
+			 "movdqu %%xmm0, (%[out])\n\t"
+			 : "=a"(ret)
+			 : "a"((unsigned long)MAGIC_SYSCALL_1),
+			   [in] "r"(xmm_in),
+			   [out] "r"(xmm_out)
+			 : "rcx", "r11", "xmm0", "memory");
+	SYSCALL_DISPATCH_OFF(glob_sel);
+
+	EXPECT_EQ(0x1337c0deUL, ret);
+	EXPECT_EQ(1UL, tramp_hits);
+	EXPECT_EQ((unsigned long)MAGIC_SYSCALL_1, tramp_seen_rax);
+	EXPECT_EQ((unsigned long)&sud_test_trampoline, tramp_seen_rcx);
+	EXPECT_EQ(SYSCALL_DISPATCH_FILTER_ALLOW, tramp_seen_sel);
+	EXPECT_EQ(xmm_in[0], xmm_out[0]);
+	EXPECT_EQ(xmm_in[1], xmm_out[1]);
+
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_OFF, 0, 0, 0));
+}
+
+TEST(trampoline_async_signal_no_restart)
+{
+	struct sigaction sa;
+	struct itimerval it;
+	unsigned long erestartsys_nr = (unsigned long)-512L;
+	unsigned long i;
+
+	if (!probe_trampoline_support(_metadata, (uintptr_t)&sud_test_trampoline))
+		return;
+
+	memset(&sa, 0, sizeof(sa));
+	sa.sa_handler = handle_tramp_sigalrm;
+	sa.sa_flags = SA_RESTART;
+	ASSERT_EQ(0, sigaction(SIGALRM, &sa, NULL));
+
+	memset(&tramp_cb, 0, sizeof(tramp_cb));
+	tramp_cb.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+	tramp_cb.selector_ptr = (uintptr_t)&glob_sel;
+	tramp_cb.trampoline_rip = (uintptr_t)&sud_test_trampoline;
+	tramp_hits = 0;
+	tramp_seen_rax = 0;
+	tramp_sigalrm_hits = 0;
+
+	SYSCALL_DISPATCH_OFF(glob_sel);
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &tramp_cb));
+
+	/*
+	 * Arm a periodic SA_RESTART SIGALRM while trapping RAX == -512
+	 * (-ERESTARTSYS). Because the kernel clears orig_ax = -1 after
+	 * syscall_rollback(), pending async signals must not rewind
+	 * trampoline_rip by 2 bytes.
+	 */
+	memset(&it, 0, sizeof(it));
+	it.it_interval.tv_usec = 200;
+	it.it_value.tv_usec = 200;
+	ASSERT_EQ(0, setitimer(ITIMER_REAL, &it, NULL));
+
+	for (i = 0; i < 200000; i++) {
+		unsigned long ret;
+
+		SYSCALL_DISPATCH_ON(glob_sel);
+		__asm__ volatile("syscall\n\t"
+				 : "=a"(ret)
+				 : "a"(erestartsys_nr)
+				 : "rcx", "r11", "memory");
+		EXPECT_TRUE(ret == 0x1337c0deUL ||
+			    ret == (unsigned long)-ENOSYS);
+		if (i >= 4000 && tramp_sigalrm_hits >= 5)
+			break;
+	}
+	SYSCALL_DISPATCH_OFF(glob_sel);
+
+	memset(&it, 0, sizeof(it));
+	ASSERT_EQ(0, setitimer(ITIMER_REAL, &it, NULL));
+	ASSERT_EQ(0, prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			   PR_SYS_DISPATCH_OFF, 0, 0, 0));
+
+	EXPECT_GT(tramp_hits, 2000UL);
+	EXPECT_EQ(erestartsys_nr, tramp_seen_rax);
+	EXPECT_GT(tramp_sigalrm_hits, 0);
+}
+
+TEST(trampoline_ptrace_syscall_no_spurious_exit)
+{
+	int sys_stops = 0;
+	int spurious_stops = 0;
+	pid_t pid;
+	int status;
+
+	if (!probe_trampoline_support(_metadata, (uintptr_t)&sud_test_trampoline))
+		return;
+
+	pid = fork();
+	ASSERT_GE(pid, 0);
+
+	if (pid == 0) {
+		unsigned long ret;
+
+		memset(&tramp_cb, 0, sizeof(tramp_cb));
+		tramp_cb.flags = PR_SYS_DISPATCH_EXCLUSIVE_ON;
+		tramp_cb.selector_ptr = (uintptr_t)&glob_sel;
+		tramp_cb.trampoline_rip = (uintptr_t)&sud_test_trampoline;
+		tramp_hits = 0;
+
+		SYSCALL_DISPATCH_OFF(glob_sel);
+		if (ptrace(PTRACE_TRACEME, 0, NULL, NULL) != 0)
+			_exit(2);
+		raise(SIGSTOP);
+
+		if (prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			  PR_SYS_DISPATCH_TRAMPOLINE_ON, 0, 0, &tramp_cb) != 0)
+			_exit(3);
+
+		SYSCALL_DISPATCH_ON(glob_sel);
+		__asm__ volatile("syscall\n\t"
+				 : "=a"(ret)
+				 : "a"((unsigned long)MAGIC_SYSCALL_1)
+				 : "rcx", "r11", "memory");
+		SYSCALL_DISPATCH_OFF(glob_sel);
+
+		if (prctl(PR_SET_SYSCALL_USER_DISPATCH,
+			  PR_SYS_DISPATCH_OFF, 0, 0, 0) != 0)
+			_exit(4);
+		if (ret != 0x1337c0deUL || tramp_hits != 1)
+			_exit(5);
+		raise(SIGSTOP);
+		_exit(0);
+	}
+
+	ASSERT_EQ(pid, waitpid(pid, &status, 0));
+	ASSERT_TRUE(WIFSTOPPED(status));
+	ASSERT_EQ(0, ptrace(PTRACE_SETOPTIONS, pid, NULL,
+			    (void *)PTRACE_O_TRACESYSGOOD));
+	ASSERT_EQ(0, ptrace(PTRACE_SYSCALL, pid, NULL, NULL));
+
+	while (waitpid(pid, &status, 0) == pid) {
+		if (WIFEXITED(status) || WIFSIGNALED(status))
+			break;
+		if (WIFSTOPPED(status)) {
+			int sig = WSTOPSIG(status);
+
+			if (sig == (SIGTRAP | 0x80)) {
+				struct user_regs_struct regs;
+
+				if (ptrace(PTRACE_GETREGS, pid, NULL, &regs) == 0 &&
+				    (regs.rip == (unsigned long)&sud_test_trampoline ||
+				     (long)regs.orig_rax == -1L ||
+				     regs.rax == (unsigned long)MAGIC_SYSCALL_1))
+					spurious_stops++;
+				sys_stops++;
+				ptrace(PTRACE_SYSCALL, pid, NULL, NULL);
+			} else if (sig == SIGSTOP) {
+				ptrace(PTRACE_CONT, pid, NULL, NULL);
+			} else {
+				ptrace(PTRACE_SYSCALL, pid, NULL, (void *)(long)sig);
+			}
+		}
+	}
+
+	EXPECT_TRUE(WIFEXITED(status));
+	EXPECT_EQ(0, WEXITSTATUS(status));
+	EXPECT_EQ(0, spurious_stops);
+	EXPECT_EQ(0, sys_stops & 1);
+}
+#endif
+
 TEST_HARNESS_MAIN

-- 
2.56.1

