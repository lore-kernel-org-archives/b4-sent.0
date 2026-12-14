From: Keno Fischer <keno@chroniton.ai>
Date: Mon, 14 Dec 2026 14:12:53 +0100
Subject: [PATCH 4/5] arm64: hw_breakpoint: End the step-over when its
 instruction completes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-arm64-hwbp-stepover-v1-4-2f2edb5d42d7@chroniton.ai>
References: <20261214-arm64-hwbp-stepover-v1-0-2f2edb5d42d7@chroniton.ai>
In-Reply-To: <20261214-arm64-hwbp-stepover-v1-0-2f2edb5d42d7@chroniton.ai>
To: Oleg Nesterov <oleg@redhat.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>
Cc: linux-arm-kernel@lists.infradead.org, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ada Couprie Diaz <ada.coupriediaz@arm.com>, 
 Robert O'Callahan <robert@ocallahan.org>, Yichao Yu <yyc1992@gmail.com>, 
 =?utf-8?q?=E6=AF=9B=E5=87=A1?= <tybb1992@gmail.com>, 
 Keno Fischer <keno@chroniton.ai>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=4944;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=uOs/v3C1GKY5kdPQx2BLkee3rcOKpzU2i3ZDTiKzYeA=;
 b=r9wcUFiFQqtHCPaPsD+s3NTu0luLwJSsKCJO0+5pX2NI1IQncs2Z0x/4ajeK8SInOGN9GbnGn
 ZVlAUWR1MozCcwqPaDMuQzNRPPXG++eXgKgOqneedyK8Ifk3qJgTo+q
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

perf steps over break/watchpoints by single-stepping over them with
the corresponding break/watchpoints disabled, re-enabling them in the
next single-step trap. However, it is possible to take a ptrace trap
after the instruction completes, but before the single-step handler
runs to re-enable the break/watchpoints. If this writes registers
and PTRACE_CONT's (which for complicated reasons resets SS and thus skips
the trap for the current instruction), then we will never take a
single-step trap for the instruction we're stepping over.
If the next instruction were to trigger a break or watchpoint,
we would miss it.

Fix that by re-enabling break/watchpoints as soon as
we know the instruction is complete, so any later ptrace
stepping cannot interfere.

Signed-off-by: Keno Fischer <keno@chroniton.ai>
Fixes: 478fcb2cdb23 ("arm64: Debugging support")
Cc: stable@vger.kernel.org
---
 arch/arm64/include/asm/debug-monitors.h |  6 ++++++
 arch/arm64/kernel/debug-monitors.c      |  2 ++
 arch/arm64/kernel/hw_breakpoint.c       | 20 ++++++++++++++++++++
 arch/arm64/kernel/ptrace.c              |  2 +-
 arch/arm64/kernel/signal.c              |  7 +++++++
 5 files changed, 36 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/include/asm/debug-monitors.h b/arch/arm64/include/asm/debug-monitors.h
index 64c6a1d4f20c..d9ff9fe47167 100644
--- a/arch/arm64/include/asm/debug-monitors.h
+++ b/arch/arm64/include/asm/debug-monitors.h
@@ -79,6 +79,7 @@ void kernel_fastforward_single_step(struct pt_regs *regs);
 
 #ifdef CONFIG_HAVE_HW_BREAKPOINT
 bool try_step_suspended_breakpoints(struct pt_regs *regs);
+bool hw_breakpoint_step_completed(struct task_struct *task);
 bool hw_breakpoint_step_only(struct task_struct *tsk);
 #else
 static inline bool try_step_suspended_breakpoints(struct pt_regs *regs)
@@ -86,6 +87,11 @@ static inline bool try_step_suspended_breakpoints(struct pt_regs *regs)
 	return false;
 }
 
+static inline bool hw_breakpoint_step_completed(struct task_struct *task)
+{
+	return false;
+}
+
 static inline bool hw_breakpoint_step_only(struct task_struct *tsk)
 {
 	return false;
diff --git a/arch/arm64/kernel/debug-monitors.c b/arch/arm64/kernel/debug-monitors.c
index e271fbac5f82..222399138902 100644
--- a/arch/arm64/kernel/debug-monitors.c
+++ b/arch/arm64/kernel/debug-monitors.c
@@ -327,6 +327,8 @@ NOKPROBE_SYMBOL(user_rewind_single_step);
 
 void user_fastforward_single_step(struct task_struct *task)
 {
+	hw_breakpoint_step_completed(task);
+
 	if (test_tsk_thread_flag(task, TIF_SINGLESTEP))
 		clear_regs_spsr_ss(task_pt_regs(task));
 }
diff --git a/arch/arm64/kernel/hw_breakpoint.c b/arch/arm64/kernel/hw_breakpoint.c
index 91b2967c71e0..e2b5acb72ec5 100644
--- a/arch/arm64/kernel/hw_breakpoint.c
+++ b/arch/arm64/kernel/hw_breakpoint.c
@@ -908,6 +908,26 @@ static bool finish_user_step_over(struct task_struct *task)
 }
 NOKPROBE_SYMBOL(finish_user_step_over);
 
+/*
+ * @task's single-stepped instruction has completed without the step
+ * exception having been taken: an SVC, an instruction the kernel emulated,
+ * or one after which an interrupt was taken first.
+ * Re-arm the break-/watchpoints.
+ * Returns true if the step was only to step over a breakpoint or watchpoint.
+ */
+bool hw_breakpoint_step_completed(struct task_struct *task)
+{
+	unsigned long flags;
+	bool step_only;
+
+	local_irq_save(flags);
+	step_only = finish_user_step_over(task);
+	local_irq_restore(flags);
+
+	return step_only;
+}
+NOKPROBE_SYMBOL(hw_breakpoint_step_completed);
+
 /*
  * Handle single-step exception.
  */
diff --git a/arch/arm64/kernel/ptrace.c b/arch/arm64/kernel/ptrace.c
index 5951b87ec19e..0471d4cf45e8 100644
--- a/arch/arm64/kernel/ptrace.c
+++ b/arch/arm64/kernel/ptrace.c
@@ -2494,7 +2494,7 @@ void syscall_trace_exit(struct pt_regs *regs)
 	if (flags & _TIF_SYSCALL_TRACEPOINT)
 		trace_sys_exit(regs, syscall_get_return_value(current, regs));
 
-	if ((flags & _TIF_SINGLESTEP) && !hw_breakpoint_step_only(current))
+	if ((flags & _TIF_SINGLESTEP) && !hw_breakpoint_step_completed(current))
 		report_syscall_exit_step(regs);
 	else if (flags & _TIF_SYSCALL_TRACE)
 		report_syscall_exit(regs);
diff --git a/arch/arm64/kernel/signal.c b/arch/arm64/kernel/signal.c
index b8f736cb39d1..bcbeee9417ce 100644
--- a/arch/arm64/kernel/signal.c
+++ b/arch/arm64/kernel/signal.c
@@ -1618,6 +1618,13 @@ void arch_do_signal_or_restart(struct pt_regs *regs)
 	struct ksignal ksig;
 	bool syscall = in_syscall(regs);
 
+	/*
+	 * An interrupt can be taken after a single-stepped instruction has
+	 * completed and before the step exception (SPSR.SS clear).
+	 */
+	if (test_thread_flag(TIF_SINGLESTEP) && !(regs->pstate & DBG_SPSR_SS))
+		hw_breakpoint_step_completed(current);
+
 	/*
 	 * If we were from a system call, check for system call restarting...
 	 */

-- 
2.53.0

