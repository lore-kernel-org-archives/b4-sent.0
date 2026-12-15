From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:30:56 +0000
Subject: [PATCH 1/6] sh: fpu: Decode the source register of fcnvds
 correctly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-1-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=2139;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=bE5qx5le82qOC6ftZE4gf9M9ivrfSMsTiugm33liBZ8=;
 b=YvNyK+odna6sGYctC0Fa9QMeTW0o0+X1sNtz9msXci+zKFhQRFJCz2vRhKgmzuUAmdnGnfgRl
 rLLG1Tgk+5UCcBiN4+7ul6gyioj7xadGOGf/icYZlYW8/infTh4yRpn
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fcnvds DRm,FPUL is encoded as 1111 mmm0 1011 1101: bits 8-11 hold the
FR number of the even register that starts DRm. ieee_fpe_handler()
masks that field with 0x7, so for DR8, DR10, DR12 and DR14 it reads
DR0, DR2, DR4 and DR6 instead.

When a subnormal in DR8 or above raises the FPU error exception, the
handler then looks at the wrong register. If that register holds a
normal number, infinity or NaN, the instruction is not emulated and
the task gets SIGFPE. If it holds a zero or a subnormal, the handler
converts the wrong value and leaves FPUL and the FPSCR flags wrong.
Compiled code hits this whenever gcc picks DR8 or above for the
operand, e.g. "fcnvds dr8,fpul" on 0x0000000000000001 with a normal
number in DR0 kills the task.

Use the full four-bit field. Also match the opcode exactly: the
0xf0bd mask accepted any instruction with those bits set, such as
ftrv (0xf1fd), as fcnvds.

Tested on an SH7751R (I-O DATA LANDISK): fcnvds of a subnormal from
each of DR0..DR14 now gives +0.0 in FPUL with the inexact and
underflow flags set, where DR8..DR14 previously raised SIGFPE.

Fixes: 0f6dee232f84 ("sh: fcnvds fix with denormalized numbers on SH-4 FPU.")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/kernel/cpu/sh4/fpu.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/sh/kernel/cpu/sh4/fpu.c b/arch/sh/kernel/cpu/sh4/fpu.c
index 03ffd8cdf5424478a0840ad2f0903d4a318afa80..e488cd5f2362bb5c723c1d828e34ab668aaee321 100644
--- a/arch/sh/kernel/cpu/sh4/fpu.c
+++ b/arch/sh/kernel/cpu/sh4/fpu.c
@@ -358,13 +358,13 @@ static int ieee_fpe_handler(struct pt_regs *regs)
 
 		regs->pc = nextpc;
 		return 1;
-	} else if ((finsn & 0xf0bd) == 0xf0bd) {
+	} else if ((finsn & 0xf1ff) == 0xf0bd) {
 		/* fcnvds - double to single precision convert */
 		struct task_struct *tsk = current;
 		int m;
 		unsigned int hx;
 
-		m = (finsn >> 8) & 0x7;
+		m = (finsn >> 8) & 0xf;
 		hx = tsk->thread.xstate->hardfpu.fp_regs[m];
 
 		if ((tsk->thread.xstate->hardfpu.fpscr & FPSCR_CAUSE_ERROR)

-- 
2.47.3

