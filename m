From: Keno Fischer <keno@chroniton.ai>
Date: Mon, 14 Dec 2026 14:12:52 +0100
Subject: [PATCH 3/5] arm64: hw_breakpoint: Factor out
 finish_user_step_over()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-arm64-hwbp-stepover-v1-3-2f2edb5d42d7@chroniton.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=2968;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=ZEr6yWfuEX3t57gH8Sb1SNXsDoCHe1nGNmHVgt9EVKQ=;
 b=Ey1fvjUCBHDCnq1/0d2K2xTMiMaRqc6/9+gwxj5ucoLtFq7+qkcs0WDp9YaegemZ2WTWCwNwD
 9vmWtnGPzGwB5bHURvHZLotlsjC5ycA1Nau7/Trj42KPeMf+5h8GLOE
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Preparatory commit. Move the end of a step over a breakpoint or
watchpoint out of try_step_suspended_breakpoints(), so that the next
commit can also end it outside the single-step exception handler. It
takes a task so that user_fastforward_single_step() can pass its own.
No functional change.

Cc: stable@vger.kernel.org
Signed-off-by: Keno Fischer <keno@chroniton.ai>
---
 arch/arm64/kernel/hw_breakpoint.c | 61 +++++++++++++++++++++++++--------------
 1 file changed, 40 insertions(+), 21 deletions(-)

diff --git a/arch/arm64/kernel/hw_breakpoint.c b/arch/arm64/kernel/hw_breakpoint.c
index 6b4891efd8f3..91b2967c71e0 100644
--- a/arch/arm64/kernel/hw_breakpoint.c
+++ b/arch/arm64/kernel/hw_breakpoint.c
@@ -869,6 +869,45 @@ void do_watchpoint(unsigned long addr, unsigned long esr, struct pt_regs *regs)
 }
 NOKPROBE_SYMBOL(do_watchpoint);
 
+/*
+ * Called whenever @task has finished stepping over an instruction for which
+ * we disabled break- and/or watchpoints.
+ * Returns true if the step was only to step over a breakpoint or watchpoint.
+ */
+static bool finish_user_step_over(struct task_struct *task)
+{
+	struct debug_info *debug_info = &task->thread.debug;
+	bool stepping_over = false;
+
+	if (debug_info->bps_disabled) {
+		debug_info->bps_disabled = 0;
+		if (task == current)
+			toggle_bp_registers(AARCH64_DBG_REG_BCR,
+					    DBG_ACTIVE_EL0, 1);
+		stepping_over = true;
+	}
+
+	if (debug_info->wps_disabled) {
+		debug_info->wps_disabled = 0;
+		if (task == current)
+			toggle_bp_registers(AARCH64_DBG_REG_WCR,
+					    DBG_ACTIVE_EL0, 1);
+		stepping_over = true;
+	}
+
+	if (!stepping_over)
+		return false;
+
+	if (debug_info->suspended_step) {
+		debug_info->suspended_step = 0;
+		return false;
+	}
+
+	user_disable_single_step(task);
+	return true;
+}
+NOKPROBE_SYMBOL(finish_user_step_over);
+
 /*
  * Handle single-step exception.
  */
@@ -884,27 +923,7 @@ bool try_step_suspended_breakpoints(struct pt_regs *regs)
 	 * false if we need to handle a single-step.
 	 */
 	if (user_mode(regs)) {
-		if (debug_info->bps_disabled) {
-			debug_info->bps_disabled = 0;
-			toggle_bp_registers(AARCH64_DBG_REG_BCR, DBG_ACTIVE_EL0, 1);
-			handled_exception = true;
-		}
-
-		if (debug_info->wps_disabled) {
-			debug_info->wps_disabled = 0;
-			toggle_bp_registers(AARCH64_DBG_REG_WCR, DBG_ACTIVE_EL0, 1);
-			handled_exception = true;
-		}
-
-		if (handled_exception) {
-			if (debug_info->suspended_step) {
-				debug_info->suspended_step = 0;
-				/* Allow exception handling to fall-through. */
-				handled_exception = false;
-			} else {
-				user_disable_single_step(current);
-			}
-		}
+		handled_exception = finish_user_step_over(current);
 	} else if (*kernel_step != ARM_KERNEL_STEP_NONE) {
 		toggle_bp_registers(AARCH64_DBG_REG_BCR, DBG_ACTIVE_EL1, 1);
 		toggle_bp_registers(AARCH64_DBG_REG_WCR, DBG_ACTIVE_EL1, 1);

-- 
2.53.0

