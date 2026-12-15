From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:30:59 +0000
Subject: [PATCH 4/6] sh: fpu: Keep the sticky FPSCR flags across an
 emulated instruction
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-4-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=1999;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=oxnldtkb1Ay8ZVPSBjAO0gRowHh1/30Oz/jE1VIE2Hw=;
 b=9Dqu6XMGglB4knYAp4jhKaZcdxlG3RZTPOPeDtaQ5nIJv+9AU3nt+aeC5wUb9nn0AoGA6YuLo
 Nn5TaEaXcMFCzfvwyPeIPvQyystePp98UsR2k4COdKle8jateHOiK3f
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After emulating an instruction, the SH-4 FPU error handler clears both
the cause and the flag fields of the saved FPSCR and then sets them to
the exceptions of the emulated instruction alone. The flag field is
the sticky IEEE 754 status, which the FPU only ever sets and which
software clears explicitly (feclearexcept()). Clearing it loses every
exception raised before the emulated instruction: a program that
checks fetestexcept() after a computation misses an earlier overflow
or invalid operation if a subnormal operand came along later.

Clear only the cause field, and OR the new exceptions into the flags,
as the FPU does for the instructions it executes itself.

Tested on an SH7751R (I-O DATA LANDISK): with all FPSCR flags set
beforehand, emulated fadd, fsub, fmul and fdiv with subnormal operands
now leave them set, matching QEMU's SH-4 FPU; before, they were
cleared.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/kernel/cpu/sh4/fpu.c | 6 ++----
 1 file changed, 2 insertions(+), 4 deletions(-)

diff --git a/arch/sh/kernel/cpu/sh4/fpu.c b/arch/sh/kernel/cpu/sh4/fpu.c
index e488cd5f2362bb5c723c1d828e34ab668aaee321..c0e9956113c541a437dae0e9e666c178557a8054 100644
--- a/arch/sh/kernel/cpu/sh4/fpu.c
+++ b/arch/sh/kernel/cpu/sh4/fpu.c
@@ -406,11 +406,9 @@ BUILD_TRAP_HANDLER(fpu_error)
 	__unlazy_fpu(tsk, regs);
 	fpu_exception_flags = 0;
 	if (ieee_fpe_handler(regs)) {
-		tsk->thread.xstate->hardfpu.fpscr &=
-		    ~(FPSCR_CAUSE_MASK | FPSCR_FLAG_MASK);
+		tsk->thread.xstate->hardfpu.fpscr &= ~FPSCR_CAUSE_MASK;
 		tsk->thread.xstate->hardfpu.fpscr |= fpu_exception_flags;
-		/* Set the FPSCR flag as well as cause bits - simply
-		 * replicate the cause */
+		/* Accumulate the new causes in the sticky flag bits */
 		tsk->thread.xstate->hardfpu.fpscr |= (fpu_exception_flags >> 10);
 		grab_fpu(regs);
 		restore_fpu(tsk);

-- 
2.47.3

