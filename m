From: Alexander Arnold <alexanderjarnold@icloud.com>
Date: Thu, 31 Dec 2026 00:35:53 +0000
Subject: [PATCH RFC 1/3] entry/sud: add PR_SYS_DISPATCH_TRAMPOLINE_ON core
 plumbing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-sud-trampoline-v1-1-450f07bf57c2@icloud.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798677352; l=17629;
 i=alexanderjarnold@icloud.com; h=from:subject:message-id;
 bh=XMPnRPTRIF68GMa+5Nu0Qht2ZmZ8ZcXq+ekC25YkjWw=;
 b=H/3khK82eqI3Ob1l8RRpDs0UbKEI6E8Dxl36wlMfmfemmzhSBxIFeMUzBhhdhK4UAAS0OlwG+
 kTvuZvvs+rZBEtR3jDG11cxuc1iwuGI0WNpQAlCxRjr23Lqo5Dz9SWj
X-Developer-Key: i=alexanderjarnold@icloud.com; a=ed25519;
 pk=tzFBo81ORhridbhPGaRQw86eHYpxfRuXgYGoQB1JCKQ=
X-Endpoint-Received: by B4 Relay for alexanderjarnold@icloud.com/default with auth_id=2056
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On architectures with costly signal delivery (such as x86-64, where
SIGSYS setup_rt_frame() saves extended FPU/AVX/AVX-512 state and calls
fpu__clear_user_states()), Syscall User Dispatch (SUD) incurs ~1.5-1.6 us
of kernel entry overhead per intercepted syscall even when userspace
avoids rt_sigreturn() on exit.

Add PR_SYS_DISPATCH_TRAMPOLINE_ON (3) to PR_SET_SYSCALL_USER_DISPATCH
together with struct syscall_user_dispatch_trampoline and architecture
hooks (arch_validate_sud_trampoline() and
arch_syscall_user_dispatch_trampoline()):

    struct syscall_user_dispatch_trampoline {
        __u64 flags;           /* EXCLUSIVE_ON or INCLUSIVE_ON */
        __u64 selector_ptr;    /* Userspace per-thread selector byte */
        __u64 saved_rip;       /* Written by kernel: return PC */
        __u64 saved_rflags;    /* Written by kernel: saved flags */
        __u64 trampoline_rip;  /* Canonical userspace trampoline PC */
        __u64 reserved;        /* Must be 0 */
    };

Key semantics enforced by the generic layer:
- Architectures without trampoline support inherit weak defaults that
  reject registration with -EOPNOTSUPP and fall back to SIGSYS.
- Legacy 32-byte PTRACE_(GET|SET)_SYSCALL_USER_DISPATCH_CONFIG keeps
  sizeof(struct ptrace_sud_config) unchanged, returning -EOPNOTSUPP on
  GET while trampoline mode is active and rejecting
  PR_SYS_DISPATCH_TRAMPOLINE_ON on SET with -EINVAL.
- A 48-byte struct ptrace_sud_config_v2 extends
  PTRACE_(GET|SET)_SYSCALL_USER_DISPATCH_CONFIG by size so CRIU and
  checkpoint/restore tools can inspect and restore trampoline state
  without reading tracee memory via copy_from_user(). Cross-task
  address validation untags pointers against the tracee's mm using
  untagged_addr_remote() under mmap_read_lock(), rejects NULL-untagged
  (tag-only LAM), wrap-around, and 64->32 truncated fields, and
  validates rip, trampoline_tls, and selector through
  arch_validate_sud_trampoline().
- sysctl kernel.syscall_user_dispatch=0 denies trampoline registration
  immediately with -EPERM before reading userspace or calling arch
  validators, while still allowing disarming via PR_SYS_DISPATCH_OFF.
- Fatal selector faults and invalid selector bytes mark sd->on_dispatch
  before calling force_exit_sig() so syscall_exit_work() suppresses
  unpaired PTRACE_SYSCALL, audit, and tracepoint exit events for a
  syscall that never entered.
- Both PR_SYS_DISPATCH_EXCLUSIVE_ON and PR_SYS_DISPATCH_INCLUSIVE_ON
  ranges are supported via cfg.flags.
- clear_syscall_work_syscall_user_dispatch() explicitly clears
  trampoline_tls and trampoline_rip so both fork()/clone() and execve()
  reset trampoline state cleanly.

Signed-off-by: Alexander Arnold <alexanderjarnold@icloud.com>
---
 include/linux/syscall_user_dispatch.h       |  19 ++-
 include/linux/syscall_user_dispatch_types.h |   4 +
 include/uapi/linux/prctl.h                  |  12 ++
 include/uapi/linux/ptrace.h                 |  25 +++
 kernel/entry/syscall_user_dispatch.c        | 248 ++++++++++++++++++++++++++--
 5 files changed, 289 insertions(+), 19 deletions(-)

diff --git a/include/linux/syscall_user_dispatch.h b/include/linux/syscall_user_dispatch.h
index 3dd30f4b2..f440c83bf 100644
--- a/include/linux/syscall_user_dispatch.h
+++ b/include/linux/syscall_user_dispatch.h
@@ -13,6 +13,13 @@ struct pt_regs;
 
 #ifdef CONFIG_SYSCALL_USER_DISPATCH
 
+int arch_validate_sud_trampoline(struct task_struct *task,
+				 unsigned long rip,
+				 unsigned long untagged_tls,
+				 unsigned long untagged_sel);
+bool arch_syscall_user_dispatch_trampoline(struct syscall_user_dispatch *sd,
+					   struct pt_regs *regs);
+
 bool syscall_user_dispatch(struct pt_regs *regs);
 
 static __always_inline bool syscall_user_dispatch_clear_on_dispatch(void)
@@ -27,8 +34,16 @@ static __always_inline bool syscall_user_dispatch_clear_on_dispatch(void)
 int set_syscall_user_dispatch(unsigned long mode, unsigned long offset,
 			      unsigned long len, char __user *selector);
 
-#define clear_syscall_work_syscall_user_dispatch(tsk) \
-	clear_task_syscall_work(tsk, SYSCALL_USER_DISPATCH)
+static inline void clear_syscall_work_syscall_user_dispatch(struct task_struct *tsk)
+{
+	tsk->syscall_dispatch.selector = NULL;
+	tsk->syscall_dispatch.offset = 0;
+	tsk->syscall_dispatch.len = 0;
+	tsk->syscall_dispatch.trampoline_tls = NULL;
+	tsk->syscall_dispatch.trampoline_rip = 0;
+	tsk->syscall_dispatch.on_dispatch = false;
+	clear_task_syscall_work(tsk, SYSCALL_USER_DISPATCH);
+}
 
 int syscall_user_dispatch_get_config(struct task_struct *task, unsigned long size,
 				     void __user *data);
diff --git a/include/linux/syscall_user_dispatch_types.h b/include/linux/syscall_user_dispatch_types.h
index c0bdd4f76..90ff2d518 100644
--- a/include/linux/syscall_user_dispatch_types.h
+++ b/include/linux/syscall_user_dispatch_types.h
@@ -6,10 +6,14 @@
 
 #ifdef CONFIG_SYSCALL_USER_DISPATCH
 
+struct syscall_user_dispatch_trampoline;
+
 struct syscall_user_dispatch {
 	char __user	*selector;
 	unsigned long	offset;
 	unsigned long	len;
+	struct syscall_user_dispatch_trampoline __user *trampoline_tls;
+	unsigned long	trampoline_rip;
 	bool		on_dispatch;
 };
 
diff --git a/include/uapi/linux/prctl.h b/include/uapi/linux/prctl.h
index b6ec6f693..f65b37f02 100644
--- a/include/uapi/linux/prctl.h
+++ b/include/uapi/linux/prctl.h
@@ -271,6 +271,18 @@ struct prctl_mm_map {
 # define PR_SYS_DISPATCH_EXCLUSIVE_ON	1
 /* Enable dispatch for the specified range */
 # define PR_SYS_DISPATCH_INCLUSIVE_ON	2
+/* Enable zero-SIGSYS trampoline dispatch (selector arg = trampoline TLS ptr) */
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
+
 /* Legacy name for backwards compatibility */
 # define PR_SYS_DISPATCH_ON		PR_SYS_DISPATCH_EXCLUSIVE_ON
 /* The control values for the user space selector when dispatch is enabled */
diff --git a/include/uapi/linux/ptrace.h b/include/uapi/linux/ptrace.h
index 5f8ef6156..2751065fa 100644
--- a/include/uapi/linux/ptrace.h
+++ b/include/uapi/linux/ptrace.h
@@ -145,6 +145,31 @@ struct ptrace_sud_config {
 	__u64 len;
 };
 
+/*
+ * struct ptrace_sud_config_v2 - Extended per-task SUD configuration
+ * @mode:		PR_SYS_DISPATCH_OFF, PR_SYS_DISPATCH_ON, or
+ *			PR_SYS_DISPATCH_TRAMPOLINE_ON
+ * @selector:		Tracee user virtual address of SUD selector
+ * @offset:		Normalized SUD exclusion area start (virtual address)
+ * @len:		Normalized SUD exclusion area length
+ * @trampoline_tls:	Tracee user virtual address of
+ *			struct syscall_user_dispatch_trampoline (0 if inactive)
+ * @trampoline_rip:	Tracee trampoline entry address (0 if inactive)
+ *
+ * Passed to PTRACE_(GET|SET)_SYSCALL_USER_DISPATCH_CONFIG with
+ * size == sizeof(struct ptrace_sud_config_v2) so checkpoint/restore tools
+ * can inspect and restore PR_SYS_DISPATCH_TRAMPOLINE_ON state while keeping
+ * sizeof(struct ptrace_sud_config) unchanged for existing callers.
+ */
+struct ptrace_sud_config_v2 {
+	__u64 mode;
+	__u64 selector;
+	__u64 offset;
+	__u64 len;
+	__u64 trampoline_tls;
+	__u64 trampoline_rip;
+};
+
 /* 0x4212 is PTRACE_SET_SYSCALL_INFO */
 
 /*
diff --git a/kernel/entry/syscall_user_dispatch.c b/kernel/entry/syscall_user_dispatch.c
index 7d1dd7f1b..79730beb9 100644
--- a/kernel/entry/syscall_user_dispatch.c
+++ b/kernel/entry/syscall_user_dispatch.c
@@ -4,9 +4,11 @@
  */
 #include <linux/elf.h>
 #include <linux/entry-common.h>
+#include <linux/mm.h>
 #include <linux/prctl.h>
 #include <linux/ptrace.h>
 #include <linux/sched.h>
+#include <linux/sched/mm.h>
 #include <linux/sched/signal.h>
 #include <linux/sched/task_stack.h>
 #include <linux/signal.h>
@@ -18,6 +20,20 @@
 
 static bool syscall_user_dispatch_allowed __read_mostly = true;
 
+int __weak arch_validate_sud_trampoline(struct task_struct *task,
+					unsigned long rip,
+					unsigned long untagged_tls,
+					unsigned long untagged_sel)
+{
+	return -EOPNOTSUPP;
+}
+
+bool __weak arch_syscall_user_dispatch_trampoline(struct syscall_user_dispatch *sd,
+						  struct pt_regs *regs)
+{
+	return false;
+}
+
 static void trigger_sigsys(struct pt_regs *regs)
 {
 	struct kernel_siginfo info;
@@ -46,6 +62,7 @@ bool syscall_user_dispatch(struct pt_regs *regs)
 
 	if (likely(sd->selector)) {
 		if (unlikely(get_user(state, untagged_addr(sd->selector)))) {
+			sd->on_dispatch = true;
 			force_exit_sig(SIGSEGV);
 			return true;
 		}
@@ -54,6 +71,7 @@ bool syscall_user_dispatch(struct pt_regs *regs)
 			return false;
 
 		if (state != SYSCALL_DISPATCH_FILTER_BLOCK) {
+			sd->on_dispatch = true;
 			force_exit_sig(SIGSYS);
 			return true;
 		}
@@ -61,6 +79,10 @@ bool syscall_user_dispatch(struct pt_regs *regs)
 
 	sd->on_dispatch = true;
 	syscall_rollback(current, regs);
+	if (sd->trampoline_tls &&
+	    arch_syscall_user_dispatch_trampoline(sd, regs))
+		return true;
+
 	trigger_sigsys(regs);
 
 	return true;
@@ -70,6 +92,10 @@ static int task_set_syscall_user_dispatch(struct task_struct *task, unsigned lon
 					  unsigned long offset, unsigned long len,
 					  char __user *selector)
 {
+	struct syscall_user_dispatch_trampoline __user *tramp_tls = NULL;
+	unsigned long tramp_rip = 0;
+	int ret;
+
 	switch (mode) {
 	case PR_SYS_DISPATCH_OFF:
 		if (offset || len || selector)
@@ -95,6 +121,72 @@ static int task_set_syscall_user_dispatch(struct task_struct *task, unsigned lon
 		offset = offset + len;
 		len = -len;
 		break;
+	case PR_SYS_DISPATCH_TRAMPOLINE_ON: {
+		struct syscall_user_dispatch_trampoline cfg;
+		void __user *untagged_tls;
+		void __user *untagged_sel;
+
+		/*
+		 * Cross-task ptrace configuration cannot use copy_from_user()
+		 * or untagged_addr() against current->mm.
+		 */
+		if (task != current)
+			return -EINVAL;
+		if (!syscall_user_dispatch_allowed)
+			return -EPERM;
+		if (!selector)
+			return -EFAULT;
+
+		tramp_tls = (struct syscall_user_dispatch_trampoline __user *)selector;
+		untagged_tls = untagged_addr(tramp_tls);
+		if (!untagged_tls ||
+		    (unsigned long)untagged_tls + sizeof(*tramp_tls) <
+		    (unsigned long)untagged_tls ||
+		    !access_ok(untagged_tls, sizeof(*tramp_tls)))
+			return -EFAULT;
+		if (copy_from_user(&cfg, untagged_tls, sizeof(cfg)))
+			return -EFAULT;
+
+		if (cfg.reserved)
+			return -EINVAL;
+
+		switch (cfg.flags) {
+		case PR_SYS_DISPATCH_EXCLUSIVE_ON:
+			if (offset && offset + len <= offset)
+				return -EINVAL;
+			break;
+		case PR_SYS_DISPATCH_INCLUSIVE_ON:
+			if (len == 0 || offset + len <= offset)
+				return -EINVAL;
+			offset = offset + len;
+			len = -len;
+			break;
+		default:
+			return -EINVAL;
+		}
+
+		if (!cfg.selector_ptr || !cfg.trampoline_rip)
+			return -EINVAL;
+
+		if (cfg.selector_ptr != (uintptr_t)cfg.selector_ptr ||
+		    cfg.trampoline_rip != (unsigned long)cfg.trampoline_rip)
+			return -EFAULT;
+
+		selector = (char __user *)(uintptr_t)cfg.selector_ptr;
+		untagged_sel = untagged_addr(selector);
+		if (!untagged_sel || !access_ok(untagged_sel, sizeof(*selector)))
+			return -EFAULT;
+
+		ret = arch_validate_sud_trampoline(task,
+						   (unsigned long)cfg.trampoline_rip,
+						   (unsigned long)untagged_tls,
+						   (unsigned long)untagged_sel);
+		if (ret)
+			return ret;
+
+		tramp_rip = (unsigned long)cfg.trampoline_rip;
+		break;
+	}
 	default:
 		return -EINVAL;
 	}
@@ -119,6 +211,8 @@ static int task_set_syscall_user_dispatch(struct task_struct *task, unsigned lon
 	task->syscall_dispatch.selector = selector;
 	task->syscall_dispatch.offset = offset;
 	task->syscall_dispatch.len = len;
+	task->syscall_dispatch.trampoline_tls = tramp_tls;
+	task->syscall_dispatch.trampoline_rip = tramp_rip;
 	task->syscall_dispatch.on_dispatch = false;
 
 	if (mode != PR_SYS_DISPATCH_OFF)
@@ -139,39 +233,159 @@ int syscall_user_dispatch_get_config(struct task_struct *task, unsigned long siz
 				     void __user *data)
 {
 	struct syscall_user_dispatch *sd = &task->syscall_dispatch;
-	struct ptrace_sud_config cfg;
 
-	if (size != sizeof(cfg))
+	if (size == sizeof(struct ptrace_sud_config)) {
+		struct ptrace_sud_config cfg;
+
+		if (sd->trampoline_tls)
+			return -EOPNOTSUPP;
+
+		if (test_task_syscall_work(task, SYSCALL_USER_DISPATCH))
+			cfg.mode = PR_SYS_DISPATCH_ON;
+		else
+			cfg.mode = PR_SYS_DISPATCH_OFF;
+
+		cfg.offset = sd->offset;
+		cfg.len = sd->len;
+		cfg.selector = (__u64)(uintptr_t)sd->selector;
+
+		if (copy_to_user(data, &cfg, sizeof(cfg)))
+			return -EFAULT;
+
+		return 0;
+	}
+
+	if (size == sizeof(struct ptrace_sud_config_v2)) {
+		struct ptrace_sud_config_v2 cfg2;
+
+		if (!test_task_syscall_work(task, SYSCALL_USER_DISPATCH))
+			cfg2.mode = PR_SYS_DISPATCH_OFF;
+		else if (sd->trampoline_tls)
+			cfg2.mode = PR_SYS_DISPATCH_TRAMPOLINE_ON;
+		else
+			cfg2.mode = PR_SYS_DISPATCH_ON;
+
+		cfg2.offset = sd->offset;
+		cfg2.len = sd->len;
+		cfg2.selector = (__u64)(uintptr_t)sd->selector;
+		cfg2.trampoline_tls = (__u64)(uintptr_t)sd->trampoline_tls;
+		cfg2.trampoline_rip = sd->trampoline_rip;
+
+		if (copy_to_user(data, &cfg2, sizeof(cfg2)))
+			return -EFAULT;
+
+		return 0;
+	}
+
+	return -EINVAL;
+}
+
+static int task_set_sud_trampoline_ptrace(struct task_struct *task,
+					  const struct ptrace_sud_config_v2 *cfg2)
+{
+	struct syscall_user_dispatch_trampoline __user *tramp_tls;
+	struct mm_struct *mm;
+	void __user *untagged_tls;
+	void __user *untagged_sel;
+	char __user *selector;
+	unsigned long tramp_rip;
+	int ret;
+
+	if (!syscall_user_dispatch_allowed)
+		return -EPERM;
+
+	if (!cfg2->selector || !cfg2->trampoline_tls || !cfg2->trampoline_rip)
 		return -EINVAL;
 
-	if (test_task_syscall_work(task, SYSCALL_USER_DISPATCH))
-		cfg.mode = PR_SYS_DISPATCH_ON;
-	else
-		cfg.mode = PR_SYS_DISPATCH_OFF;
+	if (cfg2->offset && cfg2->len == 0)
+		return -EINVAL;
 
-	cfg.offset = sd->offset;
-	cfg.len = sd->len;
-	cfg.selector = (__u64)(uintptr_t)sd->selector;
+	if (cfg2->selector != (uintptr_t)cfg2->selector ||
+	    cfg2->offset != (unsigned long)cfg2->offset ||
+	    cfg2->len != (unsigned long)cfg2->len ||
+	    cfg2->trampoline_tls != (uintptr_t)cfg2->trampoline_tls ||
+	    cfg2->trampoline_rip != (unsigned long)cfg2->trampoline_rip)
+		return -EFAULT;
 
-	if (copy_to_user(data, &cfg, sizeof(cfg)))
+	selector = (char __user *)(uintptr_t)cfg2->selector;
+	tramp_tls = (struct syscall_user_dispatch_trampoline __user *)
+		(uintptr_t)cfg2->trampoline_tls;
+	tramp_rip = (unsigned long)cfg2->trampoline_rip;
+
+	mm = get_task_mm(task);
+	if (!mm)
+		return -ESRCH;
+	mmap_read_lock(mm);
+	untagged_tls = untagged_addr_remote(mm, tramp_tls);
+	untagged_sel = untagged_addr_remote(mm, selector);
+	mmap_read_unlock(mm);
+	mmput(mm);
+
+	if (!untagged_tls || !untagged_sel ||
+	    (unsigned long)untagged_tls + sizeof(*tramp_tls) <
+	    (unsigned long)untagged_tls ||
+	    !access_ok(untagged_tls, sizeof(*tramp_tls)) ||
+	    !access_ok(untagged_sel, sizeof(*selector)))
 		return -EFAULT;
 
+	ret = arch_validate_sud_trampoline(task, tramp_rip,
+					   (unsigned long)untagged_tls,
+					   (unsigned long)untagged_sel);
+	if (ret)
+		return ret;
+
+	task->syscall_dispatch.selector = selector;
+	task->syscall_dispatch.offset = (unsigned long)cfg2->offset;
+	task->syscall_dispatch.len = (unsigned long)cfg2->len;
+	task->syscall_dispatch.trampoline_tls = tramp_tls;
+	task->syscall_dispatch.trampoline_rip = tramp_rip;
+	task->syscall_dispatch.on_dispatch = false;
+	set_task_syscall_work(task, SYSCALL_USER_DISPATCH);
 	return 0;
 }
 
 int syscall_user_dispatch_set_config(struct task_struct *task, unsigned long size,
 				     void __user *data)
 {
-	struct ptrace_sud_config cfg;
+	if (size == sizeof(struct ptrace_sud_config)) {
+		struct ptrace_sud_config cfg;
 
-	if (size != sizeof(cfg))
-		return -EINVAL;
+		if (copy_from_user(&cfg, data, sizeof(cfg)))
+			return -EFAULT;
 
-	if (copy_from_user(&cfg, data, sizeof(cfg)))
-		return -EFAULT;
+		return task_set_syscall_user_dispatch(task, cfg.mode, cfg.offset,
+						      cfg.len,
+						      (char __user *)(uintptr_t)cfg.selector);
+	}
+
+	if (size == sizeof(struct ptrace_sud_config_v2)) {
+		struct ptrace_sud_config_v2 cfg2;
+
+		if (copy_from_user(&cfg2, data, sizeof(cfg2)))
+			return -EFAULT;
+
+		if (cfg2.mode == PR_SYS_DISPATCH_TRAMPOLINE_ON)
+			return task_set_sud_trampoline_ptrace(task, &cfg2);
+
+		if (cfg2.trampoline_tls || cfg2.trampoline_rip)
+			return -EINVAL;
+
+		if (cfg2.mode != (unsigned long)cfg2.mode)
+			return -EINVAL;
+
+		if (cfg2.offset != (unsigned long)cfg2.offset ||
+		    cfg2.len != (unsigned long)cfg2.len ||
+		    cfg2.selector != (uintptr_t)cfg2.selector)
+			return -EFAULT;
+
+		return task_set_syscall_user_dispatch(task,
+						      (unsigned long)cfg2.mode,
+						      (unsigned long)cfg2.offset,
+						      (unsigned long)cfg2.len,
+						      (char __user *)(uintptr_t)cfg2.selector);
+	}
 
-	return task_set_syscall_user_dispatch(task, cfg.mode, cfg.offset, cfg.len,
-					      (char __user *)(uintptr_t)cfg.selector);
+	return -EINVAL;
 }
 
 #ifdef CONFIG_SYSCTL

-- 
2.56.1

