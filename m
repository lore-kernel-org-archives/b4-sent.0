From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:31:01 +0000
Subject: [PATCH 6/6] sh: fpu: Emulate fsqrt with a subnormal operand
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-6-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=8877;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=akD1U8CV3ZAcnaBD1Rm6QFj6rPy/gFKY1a1ejexTRts=;
 b=tkDSBNeyYpAWudESDv9AFR27Pfcw6P8RbT5fLdPm/4uYz1mVjvPwkKPB9PoaIOoq/U07vUeQh
 7FoCC72IHKGD3SVaLfYP5CmJJaNr9452587zTqzwcysXSBqnq6TNnQY
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With FPSCR.DN = 0, fsqrt of a subnormal raises the FPU error
exception, in single and double precision alike. ieee_fpe_handler()
does not know fsqrt, so the task gets SIGFPE (si_code SI_KERNEL)
instead of the square root, although the result is an ordinary normal
number: sqrt(4.9e-324) is 2.2e-162. gcc emits fsqrt inline under
-fno-math-errno or -ffast-math, so such code is killed by an input
that the other arithmetic instructions handle through the emulation.

Add float32_sqrt() and float64_sqrt() to the SH-4 softfloat code,
taken from SoftFloat-2b as arch/arm/nwfpe carries it, and emulate
fsqrt FRn and fsqrt DRn with them. A negative subnormal yields the
FPU's default NaN with the invalid flag, as the hardware does for any
negative operand.

Tested on an SH7751R (I-O DATA LANDISK): fsqrt of subnormals now
returns the correctly rounded square root in both precisions.

Fixes: c8c0a1aba9fa ("sh: Support denormalization on SH-4 FPU.")
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/kernel/cpu/sh4/fpu.c       |  34 ++++++++
 arch/sh/kernel/cpu/sh4/softfloat.c | 161 +++++++++++++++++++++++++++++++++++++
 2 files changed, 195 insertions(+)

diff --git a/arch/sh/kernel/cpu/sh4/fpu.c b/arch/sh/kernel/cpu/sh4/fpu.c
index 1eaa517d98b46838381306e502def3706ee6c05f..402b2e3cf3e6664e71d043c9571f167661809909 100644
--- a/arch/sh/kernel/cpu/sh4/fpu.c
+++ b/arch/sh/kernel/cpu/sh4/fpu.c
@@ -33,6 +33,8 @@ extern unsigned long long float64_sub(unsigned long long a,
 				      unsigned long long b);
 extern unsigned long int float32_sub(unsigned long int a, unsigned long int b);
 extern unsigned long int float64_to_float32(unsigned long long a);
+extern unsigned long long float64_sqrt(unsigned long long a);
+extern unsigned long int float32_sqrt(unsigned long int a);
 static unsigned int fpu_exception_flags;
 
 /*
@@ -379,6 +381,38 @@ static int ieee_fpe_handler(struct pt_regs *regs)
 		} else
 			return 0;
 
+		regs->pc = nextpc;
+		return 1;
+	} else if ((finsn & 0xf0ff) == 0xf06d) {
+		/* fsqrt */
+		struct task_struct *tsk = current;
+		int fpscr;
+		int n, prec;
+		unsigned int hx;
+
+		n = (finsn >> 8) & 0xf;
+		hx = tsk->thread.xstate->hardfpu.fp_regs[n];
+		fpscr = tsk->thread.xstate->hardfpu.fpscr;
+		prec = fpscr & FPSCR_DBL_PRECISION;
+
+		if ((fpscr & FPSCR_CAUSE_ERROR)
+		    && (prec && ((hx & 0x7fffffff) < 0x00100000))) {
+			long long llx;
+
+			/* FPU error because of denormal (doubles) */
+			llx = ((long long)hx << 32)
+			    | tsk->thread.xstate->hardfpu.fp_regs[n + 1];
+			llx = float64_sqrt(llx);
+			tsk->thread.xstate->hardfpu.fp_regs[n] = llx >> 32;
+			tsk->thread.xstate->hardfpu.fp_regs[n + 1] = llx & 0xffffffff;
+		} else if ((fpscr & FPSCR_CAUSE_ERROR)
+			   && (!prec && ((hx & 0x7fffffff) < 0x00800000))) {
+			/* FPU error because of denormal (floats) */
+			hx = float32_sqrt(hx);
+			tsk->thread.xstate->hardfpu.fp_regs[n] = hx;
+		} else
+			return 0;
+
 		regs->pc = nextpc;
 		return 1;
 	}
diff --git a/arch/sh/kernel/cpu/sh4/softfloat.c b/arch/sh/kernel/cpu/sh4/softfloat.c
index 0e101d44f84d88d772e686e108fbdac9814e65f5..ad43c53e37ded80b42e6abb0f1e21410d5dbf3e3 100644
--- a/arch/sh/kernel/cpu/sh4/softfloat.c
+++ b/arch/sh/kernel/cpu/sh4/softfloat.c
@@ -87,6 +87,8 @@ float32 float32_div(float32 a, float32 b);
 float32 float32_mul(float32 a, float32 b);
 float64 float64_mul(float64 a, float64 b);
 float32 float64_to_float32(float64 a);
+float32 float32_sqrt(float32 a);
+float64 float64_sqrt(float64 a);
 void add128(bits64 a0, bits64 a1, bits64 b0, bits64 b1, bits64 * z0Ptr,
 		   bits64 * z1Ptr);
 void sub128(bits64 a0, bits64 a1, bits64 b0, bits64 b1, bits64 * z0Ptr,
@@ -108,6 +110,7 @@ static float32 addFloat32Sigs(float32 a, float32 b, flag zSign);
 static void normalizeFloat64Subnormal(bits64 aSig, int16 * zExpPtr,
 				      bits64 * zSigPtr);
 static bits64 estimateDiv128To64(bits64 a0, bits64 a1, bits64 b);
+static bits32 estimateSqrt32(int16 aExp, bits32 a);
 static void normalizeFloat32Subnormal(bits32 aSig, int16 * zExpPtr,
 				      bits32 * zSigPtr);
 
@@ -928,3 +931,161 @@ float32 float64_to_float32(float64 a)
     }
     return roundAndPackFloat32(aSign, aExp, zSig);
 }
+
+/*
+ * The default NaN the SH-4 FPU produces for an invalid operation, as
+ * fsqrt of a negative number gives with FPSCR.DN = 0.
+ */
+#define float32_default_nan 0x7FBFFFFF
+#define float64_default_nan LIT64(0x7FF7FFFFFFFFFFFF)
+
+/*
+ * Returns an approximation to the square root of the 32-bit significand
+ * given by `a'.  Considered as an integer, `a' must be at least 2^31.  If
+ * bit 0 of `aExp' (the least significant bit of an exponent) is 1, the
+ * integer returned approximates 2^31*sqrt(`a'/2^31), where `a' is
+ * considered an integer.  If bit 0 of `aExp' is 0, the integer returned
+ * approximates 2^31*sqrt(`a'/2^30).  In either case, the approximation
+ * returned lies strictly within +/-2 of the exact value.
+ */
+static bits32 estimateSqrt32(int16 aExp, bits32 a)
+{
+	static const bits16 sqrtOddAdjustments[] = {
+		0x0004, 0x0022, 0x005D, 0x00B1, 0x011D, 0x019F, 0x0236, 0x02E0,
+		0x039C, 0x0468, 0x0545, 0x0631, 0x072B, 0x0832, 0x0946, 0x0A67
+	};
+	static const bits16 sqrtEvenAdjustments[] = {
+		0x0A2D, 0x08AF, 0x075A, 0x0629, 0x051A, 0x0429, 0x0356, 0x029E,
+		0x0200, 0x0179, 0x0109, 0x00AF, 0x0068, 0x0034, 0x0012, 0x0002
+	};
+	int8 index;
+	bits32 z;
+	bits64 A;
+
+	index = (a >> 27) & 15;
+	if (aExp & 1) {
+		z = 0x4000 + (a >> 17) - sqrtOddAdjustments[index];
+		z = ((a / z) << 14) + (z << 15);
+		a >>= 1;
+	} else {
+		z = 0x8000 + (a >> 17) - sqrtEvenAdjustments[index];
+		z = a / z + z;
+		z = (z >= 0x20000) ? 0xFFFF8000 : (z << 15);
+		if (z <= a)
+			return (bits32) (((sbits32) a) >> 1);
+	}
+	A = ((bits64) a) << 31;
+	do_div(A, z);
+	return ((bits32) A) + (z >> 1);
+}
+
+/*
+ * Returns the square root of the single-precision floating-point value `a'.
+ * The operation is performed according to the IEC/IEEE Standard for Binary
+ * Floating-point Arithmetic.
+ */
+float32 float32_sqrt(float32 a)
+{
+	flag aSign;
+	int16 aExp, zExp;
+	bits32 aSig, zSig;
+	bits64 rem, term;
+
+	aSig = extractFloat32Frac(a);
+	aExp = extractFloat32Exp(a);
+	aSign = extractFloat32Sign(a);
+	if (aExp == 0xFF) {
+		if (aSig || !aSign)
+			return a;
+		float_raise(FPSCR_CAUSE_INVALID);
+		return float32_default_nan;
+	}
+	if (aSign) {
+		if ((aExp | aSig) == 0)
+			return a;
+		float_raise(FPSCR_CAUSE_INVALID);
+		return float32_default_nan;
+	}
+	if (aExp == 0) {
+		if (aSig == 0)
+			return 0;
+		normalizeFloat32Subnormal(aSig, &aExp, &aSig);
+	}
+	zExp = ((aExp - 0x7F) >> 1) + 0x7E;
+	aSig = (aSig | 0x00800000) << 8;
+	zSig = estimateSqrt32(aExp, aSig) + 2;
+	if ((zSig & 0x7F) <= 5) {
+		if (zSig < 2) {
+			zSig = 0xFFFFFFFF;
+		} else {
+			aSig >>= aExp & 1;
+			term = ((bits64) zSig) * zSig;
+			rem = (((bits64) aSig) << 32) - term;
+			while ((sbits64) rem < 0) {
+				--zSig;
+				rem += (((bits64) zSig) << 1) | 1;
+			}
+			zSig |= (rem != 0);
+		}
+	}
+	shift32RightJamming(zSig, 1, &zSig);
+	return roundAndPackFloat32(0, zExp, zSig);
+}
+
+/*
+ * Returns the square root of the double-precision floating-point value `a'.
+ * The operation is performed according to the IEC/IEEE Standard for Binary
+ * Floating-point Arithmetic.
+ */
+float64 float64_sqrt(float64 a)
+{
+	flag aSign;
+	int16 aExp, zExp;
+	bits64 aSig, zSig;
+	bits64 rem0, rem1, term0, term1;
+
+	aSig = extractFloat64Frac(a);
+	aExp = extractFloat64Exp(a);
+	aSign = extractFloat64Sign(a);
+	if (aExp == 0x7FF) {
+		if (aSig || !aSign)
+			return a;
+		float_raise(FPSCR_CAUSE_INVALID);
+		return float64_default_nan;
+	}
+	if (aSign) {
+		if ((aExp | aSig) == 0)
+			return a;
+		float_raise(FPSCR_CAUSE_INVALID);
+		return float64_default_nan;
+	}
+	if (aExp == 0) {
+		if (aSig == 0)
+			return 0;
+		normalizeFloat64Subnormal(aSig, &aExp, &aSig);
+	}
+	zExp = ((aExp - 0x3FF) >> 1) + 0x3FE;
+	aSig |= LIT64(0x0010000000000000);
+	zSig = estimateSqrt32(aExp, aSig >> 21);
+	zSig <<= 31;
+	aSig <<= 9 - (aExp & 1);
+	zSig = estimateDiv128To64(aSig, 0, zSig) + zSig + 2;
+	if ((zSig & 0x3FF) <= 5) {
+		if (zSig < 2) {
+			zSig = LIT64(0xFFFFFFFFFFFFFFFF);
+		} else {
+			aSig <<= 2;
+			mul64To128(zSig, zSig, &term0, &term1);
+			sub128(aSig, 0, term0, term1, &rem0, &rem1);
+			while ((sbits64) rem0 < 0) {
+				--zSig;
+				term0 = zSig >> 63;
+				term1 = (zSig << 1) | 1;
+				add128(rem0, rem1, term0, term1, &rem0, &rem1);
+			}
+			zSig |= ((rem0 | rem1) != 0);
+		}
+	}
+	shift64RightJamming(zSig, 1, &zSig);
+	return roundAndPackFloat64(0, zExp, zSig);
+}

-- 
2.47.3

