From: Keno Fischer <keno@chroniton.ai>
Date: Mon, 14 Dec 2026 14:12:50 +0100
Subject: [PATCH 1/5] arm64: ptrace: Split the pseudo-step out of
 report_syscall_exit()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-arm64-hwbp-stepover-v1-1-2f2edb5d42d7@chroniton.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=1961;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=gIh3BPXG8BzT/MOyeKtcS0jaFc4fd/RcAuFSkwCEHSQ=;
 b=h4MgZsuznqLCJD3b9hhojCSr0g2h4hVZl0i/Qyx3qAytSYqjvun/h0/ap0HvZKDcrvRsqqQ9X
 TVcYRU/Nsf/DeQd8fkWXAZZtdeffmpLi63ezFPpc2vrotGLAXM+qFKc
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Preparatory commit. The pseudo-step does not need the register save and
the `TIF_SINGLESTEP` check is repeated. Later commits will modify that
condition, so it's better for it to be in one place.
No functional change.

Cc: stable@vger.kernel.org
Signed-off-by: Keno Fischer <keno@chroniton.ai>
---
 arch/arm64/kernel/ptrace.c | 27 ++++++++++++++-------------
 1 file changed, 14 insertions(+), 13 deletions(-)

diff --git a/arch/arm64/kernel/ptrace.c b/arch/arm64/kernel/ptrace.c
index 6a0b3a9b6125..673db7aa0141 100644
--- a/arch/arm64/kernel/ptrace.c
+++ b/arch/arm64/kernel/ptrace.c
@@ -2447,19 +2447,18 @@ static void report_syscall_exit(struct pt_regs *regs)
 	int regno;
 
 	saved_reg = ptrace_save_reg(regs, PTRACE_SYSCALL_EXIT, &regno);
-	if (!test_thread_flag(TIF_SINGLESTEP)) {
-		ptrace_report_syscall_exit(regs, 0);
-		regs->regs[regno] = saved_reg;
-	} else {
-		regs->regs[regno] = saved_reg;
+	ptrace_report_syscall_exit(regs, 0);
+	regs->regs[regno] = saved_reg;
+}
 
-		/*
-		 * Signal a pseudo-step exception since we are stepping but
-		 * tracer modifications to the registers may have rewound the
-		 * state machine.
-		 */
-		ptrace_report_syscall_exit(regs, 1);
-	}
+static void report_syscall_exit_step(struct pt_regs *regs)
+{
+	/*
+	 * Signal a pseudo-step exception since we are stepping but
+	 * tracer modifications to the registers may have rewound the
+	 * state machine.
+	 */
+	ptrace_report_syscall_exit(regs, 1);
 }
 
 int syscall_trace_enter(struct pt_regs *regs)
@@ -2495,7 +2494,9 @@ void syscall_trace_exit(struct pt_regs *regs)
 	if (flags & _TIF_SYSCALL_TRACEPOINT)
 		trace_sys_exit(regs, syscall_get_return_value(current, regs));
 
-	if (flags & (_TIF_SYSCALL_TRACE | _TIF_SINGLESTEP))
+	if (flags & _TIF_SINGLESTEP)
+		report_syscall_exit_step(regs);
+	else if (flags & _TIF_SYSCALL_TRACE)
 		report_syscall_exit(regs);
 
 	rseq_syscall(regs);

-- 
2.53.0

