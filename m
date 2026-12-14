From: Keno Fischer <keno@chroniton.ai>
Date: Mon, 14 Dec 2026 14:12:51 +0100
Subject: [PATCH 2/5] arm64: hw_breakpoint: Don't report the breakpoint
 step-over as a single-step
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-arm64-hwbp-stepover-v1-2-2f2edb5d42d7@chroniton.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=3686;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=kzfHQTkZlBCIrU8X9cF62U94zkbxAWmMxbnJxCtWWbw=;
 b=lnByUlcXdnIpcdqb/Yge+0C+idCTPhoTu2BZH2z5vz+Wz0nRoz8BQdxqp6yEWwDbgRV2sb/il
 XbVwKU9I38RDB8+cO9t7NiQ1CVBrjQ297kYEPfIRhe+Cw+E7klWw2Pk
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several places in the kernel assume that TIF_SINGLESTEP means a ptrace
singlestep. However, this is not true. The perf subsystem single-steps
over instructions that triggered break- and watchpoints. The result
is unexpected behavior.
For example, a perf breakpoint on an svc instruction would trigger
an unexpected ptrace stop (for traced children) or potentially
kill the process with an unhandled SIGTRAP (for untraced children).
Guard the appropriate conditions to only trigger when the single
stepping is done for ptrace reasons.

Fixes: ac2081cdc4d9 ("arm64: ptrace: Consistently use pseudo-singlestep exceptions")
Cc: stable@vger.kernel.org
Signed-off-by: Keno Fischer <keno@chroniton.ai>
---
 arch/arm64/include/asm/debug-monitors.h |  6 ++++++
 arch/arm64/kernel/hw_breakpoint.c       | 12 ++++++++++++
 arch/arm64/kernel/ptrace.c              |  2 +-
 arch/arm64/kernel/signal.c              |  4 +++-
 4 files changed, 22 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/include/asm/debug-monitors.h b/arch/arm64/include/asm/debug-monitors.h
index 8d5f92418838..64c6a1d4f20c 100644
--- a/arch/arm64/include/asm/debug-monitors.h
+++ b/arch/arm64/include/asm/debug-monitors.h
@@ -79,11 +79,17 @@ void kernel_fastforward_single_step(struct pt_regs *regs);
 
 #ifdef CONFIG_HAVE_HW_BREAKPOINT
 bool try_step_suspended_breakpoints(struct pt_regs *regs);
+bool hw_breakpoint_step_only(struct task_struct *tsk);
 #else
 static inline bool try_step_suspended_breakpoints(struct pt_regs *regs)
 {
 	return false;
 }
+
+static inline bool hw_breakpoint_step_only(struct task_struct *tsk)
+{
+	return false;
+}
 #endif
 
 bool try_handle_aarch32_break(struct pt_regs *regs);
diff --git a/arch/arm64/kernel/hw_breakpoint.c b/arch/arm64/kernel/hw_breakpoint.c
index 32b38967433e..6b4891efd8f3 100644
--- a/arch/arm64/kernel/hw_breakpoint.c
+++ b/arch/arm64/kernel/hw_breakpoint.c
@@ -926,6 +926,18 @@ bool try_step_suspended_breakpoints(struct pt_regs *regs)
 }
 NOKPROBE_SYMBOL(try_step_suspended_breakpoints);
 
+/*
+ * Is @tsk single-stepping only to step over a breakpoint or watchpoint that
+ * do_breakpoint() or do_watchpoint() suspended?
+ */
+bool hw_breakpoint_step_only(struct task_struct *tsk)
+{
+	struct debug_info *debug_info = &tsk->thread.debug;
+
+	return (debug_info->bps_disabled || debug_info->wps_disabled) &&
+	       !debug_info->suspended_step;
+}
+
 /*
  * Context-switcher for restoring suspended CPU-bound breakpoints.
  *
diff --git a/arch/arm64/kernel/ptrace.c b/arch/arm64/kernel/ptrace.c
index 673db7aa0141..5951b87ec19e 100644
--- a/arch/arm64/kernel/ptrace.c
+++ b/arch/arm64/kernel/ptrace.c
@@ -2494,7 +2494,7 @@ void syscall_trace_exit(struct pt_regs *regs)
 	if (flags & _TIF_SYSCALL_TRACEPOINT)
 		trace_sys_exit(regs, syscall_get_return_value(current, regs));
 
-	if (flags & _TIF_SINGLESTEP)
+	if ((flags & _TIF_SINGLESTEP) && !hw_breakpoint_step_only(current))
 		report_syscall_exit_step(regs);
 	else if (flags & _TIF_SYSCALL_TRACE)
 		report_syscall_exit(regs);
diff --git a/arch/arm64/kernel/signal.c b/arch/arm64/kernel/signal.c
index 80398ac83c3b..b8f736cb39d1 100644
--- a/arch/arm64/kernel/signal.c
+++ b/arch/arm64/kernel/signal.c
@@ -1597,7 +1597,9 @@ static void handle_signal(struct ksignal *ksig, struct pt_regs *regs)
 	ret |= !valid_user_regs(&regs->user_regs, current);
 
 	/* Step into the signal handler if we are stepping */
-	signal_setup_done(ret, ksig, test_thread_flag(TIF_SINGLESTEP));
+	signal_setup_done(ret, ksig,
+			  test_thread_flag(TIF_SINGLESTEP) &&
+			  !hw_breakpoint_step_only(current));
 }
 
 /*

-- 
2.53.0

