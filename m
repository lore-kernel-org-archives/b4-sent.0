From: Keno Fischer <keno@chroniton.ai>
Date: Mon, 14 Dec 2026 14:12:54 +0100
Subject: [PATCH 5/5] arm64: hw_breakpoint: Fix ptrace/perf single-step
 sharing state machine
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261214-arm64-hwbp-stepover-v1-5-2f2edb5d42d7@chroniton.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=6290;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=ZAS2tbdLlPgMlG1W/qlPPxiBICMSo0toCtzjN02UJ8M=;
 b=LbgyHx67rNq7VFtaYrdClXSAqGGACKHBYXuNWWODf9pcs8FNKg/ceqD/kYQsYtwBR4xG49Jtb
 jzXjN743d8nDvE1sZoG/mlGAcFF2cL+olXzO3FWjUs7XBPz7wsGSTx4
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ptrace and perf both use the hardware single-stepping functionality.
There is existing state in place to share the single-step if a perf
break/watchpoint triggers while a ptrace singlestep is in progress,
but this state machine misses the opposite case where the ptrace stop
happens second (e.g. due to a trapping instruction or a signal).
At such a stop, a non-single-stepping ptrace continue would cancel
perf's in-progress single step and thus continue the task with
breakpoints and/or watchpoints disabled. Conversely a PTRACE_SINGLESTEP
from such a stop would not be reported to the ptracer.

Fix this by performing the hardware single-step regardless if either
ptrace or perf want it (and keeping track which state we're in).
The second commit in the series ensured that such perf-only
singlesteps don't accidentally get reported as ptrace singlesteps.

Fixes: 478fcb2cdb23 ("arm64: Debugging support")
Cc: stable@vger.kernel.org
Reported-by: 毛凡 <tybb1992@gmail.com>
Closes: https://lore.kernel.org/all/CACVv+F25oZ3J6-NTT+MVGxrtj=3h=zruOP0onB6Nafq7SdC6Ag@mail.gmail.com/
Signed-off-by: Keno Fischer <keno@chroniton.ai>
---
 arch/arm64/include/asm/debug-monitors.h |  7 +++++++
 arch/arm64/include/asm/processor.h      |  4 ++--
 arch/arm64/kernel/debug-monitors.c      | 14 ++++++++++++--
 arch/arm64/kernel/hw_breakpoint.c       | 29 ++++++++++++++++++++++++-----
 4 files changed, 45 insertions(+), 9 deletions(-)

diff --git a/arch/arm64/include/asm/debug-monitors.h b/arch/arm64/include/asm/debug-monitors.h
index d9ff9fe47167..5fb6178cc5e0 100644
--- a/arch/arm64/include/asm/debug-monitors.h
+++ b/arch/arm64/include/asm/debug-monitors.h
@@ -81,6 +81,7 @@ void kernel_fastforward_single_step(struct pt_regs *regs);
 bool try_step_suspended_breakpoints(struct pt_regs *regs);
 bool hw_breakpoint_step_completed(struct task_struct *task);
 bool hw_breakpoint_step_only(struct task_struct *tsk);
+bool hw_breakpoint_step_set_user(struct task_struct *tsk, bool step);
 #else
 static inline bool try_step_suspended_breakpoints(struct pt_regs *regs)
 {
@@ -96,6 +97,12 @@ static inline bool hw_breakpoint_step_only(struct task_struct *tsk)
 {
 	return false;
 }
+
+static inline bool hw_breakpoint_step_set_user(struct task_struct *tsk,
+					       bool step)
+{
+	return false;
+}
 #endif
 
 bool try_handle_aarch32_break(struct pt_regs *regs);
diff --git a/arch/arm64/include/asm/processor.h b/arch/arm64/include/asm/processor.h
index 481f1999f7c1..2486e6860843 100644
--- a/arch/arm64/include/asm/processor.h
+++ b/arch/arm64/include/asm/processor.h
@@ -107,8 +107,8 @@ extern phys_addr_t arm64_dma_phys_limit;
 
 struct debug_info {
 #ifdef CONFIG_HAVE_HW_BREAKPOINT
-	/* Have we suspended stepping by a debugger? */
-	int			suspended_step;
+	/* Is the step over a breakpoint also a single-step to report? */
+	int			also_user_step;
 	/* Allow breakpoints and watchpoints to be disabled for this thread. */
 	int			bps_disabled;
 	int			wps_disabled;
diff --git a/arch/arm64/kernel/debug-monitors.c b/arch/arm64/kernel/debug-monitors.c
index 222399138902..f17dad067b19 100644
--- a/arch/arm64/kernel/debug-monitors.c
+++ b/arch/arm64/kernel/debug-monitors.c
@@ -382,13 +382,23 @@ void user_enable_single_step(struct task_struct *task)
 {
 	struct thread_info *ti = task_thread_info(task);
 
-	if (!test_and_set_ti_thread_flag(ti, TIF_SINGLESTEP))
+	if (!test_and_set_ti_thread_flag(ti, TIF_SINGLESTEP)) {
 		set_regs_spsr_ss(task_pt_regs(task));
+	} else if (hw_breakpoint_step_only(task)) {
+		/*
+		 * We were already stepping over a hardware
+		 * break/watchpoint. The handling for that runs
+		 * first, so it needs to know that we also want this
+		 * single step.
+		 */
+		hw_breakpoint_step_set_user(task, true);
+	}
 }
 NOKPROBE_SYMBOL(user_enable_single_step);
 
 void user_disable_single_step(struct task_struct *task)
 {
-	clear_ti_thread_flag(task_thread_info(task), TIF_SINGLESTEP);
+	if (!hw_breakpoint_step_set_user(task, false))
+		clear_ti_thread_flag(task_thread_info(task), TIF_SINGLESTEP);
 }
 NOKPROBE_SYMBOL(user_disable_single_step);
diff --git a/arch/arm64/kernel/hw_breakpoint.c b/arch/arm64/kernel/hw_breakpoint.c
index e2b5acb72ec5..d60d1e65d7af 100644
--- a/arch/arm64/kernel/hw_breakpoint.c
+++ b/arch/arm64/kernel/hw_breakpoint.c
@@ -701,7 +701,7 @@ void do_breakpoint(unsigned long esr, struct pt_regs *regs)
 			return;
 
 		if (test_thread_flag(TIF_SINGLESTEP))
-			debug_info->suspended_step = 1;
+			debug_info->also_user_step = 1;
 		else
 			user_enable_single_step(current);
 	} else {
@@ -849,7 +849,7 @@ void do_watchpoint(unsigned long addr, unsigned long esr, struct pt_regs *regs)
 			return;
 
 		if (test_thread_flag(TIF_SINGLESTEP))
-			debug_info->suspended_step = 1;
+			debug_info->also_user_step = 1;
 		else
 			user_enable_single_step(current);
 	} else {
@@ -898,8 +898,8 @@ static bool finish_user_step_over(struct task_struct *task)
 	if (!stepping_over)
 		return false;
 
-	if (debug_info->suspended_step) {
-		debug_info->suspended_step = 0;
+	if (debug_info->also_user_step) {
+		debug_info->also_user_step = 0;
 		return false;
 	}
 
@@ -974,8 +974,27 @@ bool hw_breakpoint_step_only(struct task_struct *tsk)
 	struct debug_info *debug_info = &tsk->thread.debug;
 
 	return (debug_info->bps_disabled || debug_info->wps_disabled) &&
-	       !debug_info->suspended_step;
+	       !debug_info->also_user_step;
 }
+NOKPROBE_SYMBOL(hw_breakpoint_step_only);
+
+/*
+ * ptrace and uprobes must not cancel the step over a breakpoint or
+ * watchpoint, which would leave the task's breakpoints or watchpoints
+ * disabled, only change whether the step is reported as a single-step.
+ * Returns false if @tsk isn't stepping over a breakpoint or watchpoint.
+ */
+bool hw_breakpoint_step_set_user(struct task_struct *tsk, bool step)
+{
+	struct debug_info *debug_info = &tsk->thread.debug;
+
+	if (!debug_info->bps_disabled && !debug_info->wps_disabled)
+		return false;
+
+	debug_info->also_user_step = step;
+	return true;
+}
+NOKPROBE_SYMBOL(hw_breakpoint_step_set_user);
 
 /*
  * Context-switcher for restoring suspended CPU-bound breakpoints.

-- 
2.53.0

