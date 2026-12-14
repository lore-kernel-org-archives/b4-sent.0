From: Keno Fischer <keno@chroniton.ai>
Subject: [PATCH 0/5] arm64: hw_breakpoint: Fix stepping over perf
 breakpoints
Date: Mon, 14 Dec 2026 14:12:49 +0100
Message-Id: <20261214-arm64-hwbp-stepover-v1-0-2f2edb5d42d7@chroniton.ai>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3cSiXDMT3YzypALd4pLUgvyy1CLdZCNDY5NUg1SL1GQzJaDOgqL
 UtMwKsKnRsbW1AHdA8/hlAAAA
X-Change-ID: 20261214-arm64-hwbp-stepover-c2134e0e8ec6
To: Oleg Nesterov <oleg@redhat.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>
Cc: linux-arm-kernel@lists.infradead.org, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ada Couprie Diaz <ada.coupriediaz@arm.com>, 
 Robert O'Callahan <robert@ocallahan.org>, Yichao Yu <yyc1992@gmail.com>, 
 =?utf-8?q?=E6=AF=9B=E5=87=A1?= <tybb1992@gmail.com>, 
 Keno Fischer <keno@chroniton.ai>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797253992; l=2921;
 i=keno@chroniton.ai; s=20261214; h=from:subject:message-id;
 bh=7reu1jzkfD8c6bsUKbCHGg+scs0B6DjmvbSCHFNQpao=;
 b=tOyAD3oFiAFT4ADnBtbTfvglvvp5aUWey6i+PAbjGXFYx3EdFRs5zQ2EU8GGnT9sIR9kCNMIk
 0MyZj1zJNXCD2a9fItH9ppXpp0ynAZfWd6vWmXw83kNaK/P0TChOtft
X-Developer-Key: i=keno@chroniton.ai; a=ed25519;
 pk=KjEiwaNJgeWLS1gEXqQYLmnszRyj3qni2eUBY9tlSNo=
X-Endpoint-Received: by B4 Relay for keno@chroniton.ai/20261214 with auth_id=1871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On arm64, when breakpoints and watchpoints are used for perf (as opposed
to ptrace), the kernel, after handling the relevant perf action, steps
over the triggering instructions using the hardware single step support.

However, several places in the kernel assume that stepping is only used
by ptrace or do not handle the interaction well. In particular:

- If the instruction on which the (perf) breakpoint triggers is an
  SVC, the syscall exit path assumes this was a ptrace singlestep
  and generates a pseudo-step with a forced sigtrap. This either
  generates a spurious ptrace stop (for traced processes) or kills
  the process (for untraced ones). This is fixed in patch 2.

- If a ptrace (or a uprobe) stop happens after a watch/breakpoint, the
  state machine gets confused and all breakpoints (or watchpoints,
  depending on which triggered) remain disabled (including ptrace ones)
  until the next single step. This is fixed in patch 5.

- Even with that fixed, we would miss a second watch/breakpoint on the
  next instruction following such a ptrace stop if the ptracer modified
  registers, because `valid_user_regs` would reset PSTATE.SS=1. This
  is fixed in patch 4.

The rr userspace debugger routinely runs into all three cases in the
ordinary course of its execution (even without the user explicitly
setting a breakpoint on a problematic instruction).
The patch 5 case was reported there multiple times independently (likely
assisted by AI-driven root cause analysis, since this is a bit subtle).
One of those reports was also previously forwarded to lkml [1].

The patches were written and tested on hardware (Graviton3) by AI (Claude Opus 5.5)
with minor human edits. Commit messages and cover-letter are an artisanal human creation.

[1] https://lore.kernel.org/all/CACVv+F25oZ3J6-NTT+MVGxrtj=3h=zruOP0onB6Nafq7SdC6Ag@mail.gmail.com/

Signed-off-by: Keno Fischer <keno@chroniton.ai>
---
Keno Fischer (5):
      arm64: ptrace: Split the pseudo-step out of report_syscall_exit()
      arm64: hw_breakpoint: Don't report the breakpoint step-over as a single-step
      arm64: hw_breakpoint: Factor out finish_user_step_over()
      arm64: hw_breakpoint: End the step-over when its instruction completes
      arm64: hw_breakpoint: Fix ptrace/perf single-step sharing state machine

 arch/arm64/include/asm/debug-monitors.h |  19 ++++++
 arch/arm64/include/asm/processor.h      |   4 +-
 arch/arm64/kernel/debug-monitors.c      |  16 ++++-
 arch/arm64/kernel/hw_breakpoint.c       | 116 +++++++++++++++++++++++++-------
 arch/arm64/kernel/ptrace.c              |  27 ++++----
 arch/arm64/kernel/signal.c              |  11 ++-
 6 files changed, 152 insertions(+), 41 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261214-arm64-hwbp-stepover-c2134e0e8ec6

Best regards,
-- 
Keno Fischer <keno@chroniton.ai>

