From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:31:00 +0000
Subject: [PATCH 5/6] sh: fpu: Signal enabled exceptions raised by an
 emulated instruction
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-5-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=1933;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=IHaQzRWKboKIMVtqnD+Px2CFLealJSe8zr90z5RtgSY=;
 b=glNjzRWjj/S2yexhJ+hMvlDudQstXvkSHj73uD+A4jv9kSineRkP5XJxywgySxvxqW7oTATDe
 knQdbBf5ZlvAw3Mp/VhrNJpGDkyexbBLigXJo2SOa4mbFUzeCTbYDbC
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an emulated instruction raises an IEEE exception whose trap the
task has enabled in FPSCR, the SH-4 FPU error handler is meant to send
SIGFPE. It checks for that with

	((fpscr & FPSCR_ENABLE_MASK) >> 7) & (fpu_exception_flags >> 2)

The enable bits (FPSCR bits 11:7) shift down to bits 4:0, but
fpu_exception_flags holds cause bits (FPSCR bits 16:12), which a shift
by 2 moves to bits 14:10. The two never overlap, so no exception the
emulation raises is ever signalled: with feenableexcept(FE_INEXACT),
FE_UNDERFLOW or FE_OVERFLOW, an emulated instruction with a subnormal
operand silently sets the flag, while the same exception from an
instruction the FPU executes itself delivers SIGFPE.

Shift the cause bits by 12 so they line up with the enable bits.

Tested on an SH7751R (I-O DATA LANDISK): with the trap enabled, 1.0 +
a subnormal (inexact), a subnormal double converted to float
(underflow) and 1.0 / a subnormal (overflow) now raise SIGFPE, as the
FPU does for the same exceptions on normal operands; an emulated
instruction that raises no enabled exception still does not.

Fixes: c8c0a1aba9fa ("sh: Support denormalization on SH-4 FPU.")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/kernel/cpu/sh4/fpu.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/sh/kernel/cpu/sh4/fpu.c b/arch/sh/kernel/cpu/sh4/fpu.c
index c0e9956113c541a437dae0e9e666c178557a8054..1eaa517d98b46838381306e502def3706ee6c05f 100644
--- a/arch/sh/kernel/cpu/sh4/fpu.c
+++ b/arch/sh/kernel/cpu/sh4/fpu.c
@@ -414,7 +414,7 @@ BUILD_TRAP_HANDLER(fpu_error)
 		restore_fpu(tsk);
 		task_thread_info(tsk)->status |= TS_USEDFPU;
 		if ((((tsk->thread.xstate->hardfpu.fpscr & FPSCR_ENABLE_MASK) >> 7) &
-		     (fpu_exception_flags >> 2)) == 0) {
+		     (fpu_exception_flags >> 12)) == 0) {
 			return;
 		}
 	}

-- 
2.47.3

