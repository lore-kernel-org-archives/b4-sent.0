From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:30:58 +0000
Subject: [PATCH 3/6] sh: fpu: Take the rounding mode from FPSCR.RM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-3-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=3068;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=rEqYVuau2Tlyso9bfpvNfZA+epQW2ul6ql24dSlGmrw=;
 b=7JOYmwdsbesuTzZMaldXWu77AaikXamd1wAMaWR9HraQk1/NbITt3tkaZJfDlaiG9lSxWQ/qv
 7e3vA+R6/ZkAODC+OJthdGIKefuNSU5dHmslOifymwmz9SWWDb+h+HQ
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SH-4 FPU error emulation rounds according to
float_rounding_mode(), which reads FPSCR_ROUNDING_MODE(fpscr). That
macro extracts bits 21:20, which are FPSCR.FR and FPSCR.SZ; the rounding
mode, FPSCR.RM, is bits 1:0. FR and SZ are normally 0, so every
emulated instruction (fadd, fsub, fmul, fdiv, fcnvds, ...) rounds to
nearest even when the task has selected round to zero, and the result
is then one ulp larger in magnitude than the hardware and IEEE 754
give.

Read bits 1:0. With the rounding mode read correctly, the sign of an
exact zero difference in subFloat64Sigs() and subFloat32Sigs() would
change: they return -0 when the mode is FPSCR_RM_ZERO, a value
carried over from SoftFloat's float_round_down when the code was
ported. IEEE 754 gives +0 for x - x in every mode except rounding
toward negative infinity, which the SH-4 FPU does not have, so return
+0 unconditionally.

Tested on an SH7751R (I-O DATA LANDISK): for 2000 subnormal operands
each of fadd, fmul, fdiv (single and double), fcnvds and fcnvsd, in
both rounding modes, the emulated results and IEEE exception flags now
match QEMU's SH-4 FPU, which computes subnormals directly; before,
about half of the inexact round-to-zero results were one ulp too
large. x - x of a subnormal gives +0 in both modes.

Fixes: c8c0a1aba9fa ("sh: Support denormalization on SH-4 FPU.")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/include/cpu-sh4/cpu/fpu.h  | 2 +-
 arch/sh/kernel/cpu/sh4/softfloat.c | 4 ++--
 2 files changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/sh/include/cpu-sh4/cpu/fpu.h b/arch/sh/include/cpu-sh4/cpu/fpu.h
index 29f451bfef19b45db322296b21595ed7f4055aa1..4ed83a0c1015cb664495240d594d8cd3eb8cf4a7 100644
--- a/arch/sh/include/cpu-sh4/cpu/fpu.h
+++ b/arch/sh/include/cpu-sh4/cpu/fpu.h
@@ -23,7 +23,7 @@
 #define FPSCR_CAUSE_ERROR 	(1<<17)
 
 #define FPSCR_DBL_PRECISION	(1<<19)
-#define FPSCR_ROUNDING_MODE(x)	((x >> 20) & 3)
+#define FPSCR_ROUNDING_MODE(x)	((x) & 3)
 #define FPSCR_RM_NEAREST	(0)
 #define FPSCR_RM_ZERO		(1)
 
diff --git a/arch/sh/kernel/cpu/sh4/softfloat.c b/arch/sh/kernel/cpu/sh4/softfloat.c
index ef90928b592dd67c9448d75ffa3ae281423526a2..0e101d44f84d88d772e686e108fbdac9814e65f5 100644
--- a/arch/sh/kernel/cpu/sh4/softfloat.c
+++ b/arch/sh/kernel/cpu/sh4/softfloat.c
@@ -246,7 +246,7 @@ static float64 subFloat64Sigs(float64 a, float64 b, flag zSign)
 		goto aBigger;
 	if (aSig < bSig)
 		goto bBigger;
-	return packFloat64(float_rounding_mode() == FPSCR_RM_ZERO, 0, 0);
+	return packFloat64(0, 0, 0);
       bExpBigger:
 	if (bExp == 0x7FF) {
 		return packFloat64(zSign ^ 1, 0x7FF, 0);
@@ -476,7 +476,7 @@ static float32 subFloat32Sigs(float32 a, float32 b, flag zSign)
 		goto aBigger;
 	if (aSig < bSig)
 		goto bBigger;
-	return packFloat32(float_rounding_mode() == FPSCR_RM_ZERO, 0, 0);
+	return packFloat32(0, 0, 0);
       bExpBigger:
 	if (bExp == 0xFF) {
 		return packFloat32(zSign ^ 1, 0xFF, 0);

-- 
2.47.3

