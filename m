From: Colton Pawielski <colton.pawielski@gmail.com>
Subject: [PATCH 0/6] sh: fpu: Fix SH-4 FPU error emulation
Date: Tue, 15 Dec 2026 23:30:55 +0000
Message-Id: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAK/NIWsC/x3MQQ5AMBBG4avIrE3SVpC4ilg0/JgFmo6KRNxdY
 /kt3ntIEQVKXfFQxCUqx55hy4LG1e8LWKZscsY11tmaU9Azwm+sK88hMbbElWkN4NsGVU25DBG
 z3P+1H973AxAUbixlAAAA
X-Change-ID: 20261215-upstream-sh-fpu-emu-3070eea76e35
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=5967;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=RAlnYnnWj1nSJ9xBc1auYgUKVUECnT0wrTOAYswJbjM=;
 b=PBh2Gr2PryFIK1nUWaFHPkg6gm7hpoUDFElTdB6E3Lc563aoWhlAi6+hFCEv4ro2J03KxTxIO
 4fSeFggx4iyCGwKeUabXvBkAl6TnGIUBWhMNC3PncrHXNcaeCMov7kl
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With FPSCR.DN = 0, as glibc runs the FPU, an SH-4 FPU instruction with
a subnormal operand raises the FPU error exception, and
ieee_fpe_handler() emulates the instruction. This series fixes what
goes wrong there:

1. fcnvds DRm,FPUL decodes DRm with a 3-bit mask, so for DR8..DR14 the
   handler looks at DR0..DR6. Depending on what that register holds,
   the task gets SIGFPE, or FPUL and the flags come out wrong.

2. fmul of a subnormal and an infinity raises overflow and inexact,
   and would return the largest finite number in round-to-zero mode
   once patch 3 is applied, instead of an exact infinity.

3. The emulation reads the rounding mode from FPSCR bits 21:20 (FR and
   SZ) instead of RM in bits 1:0, so it always rounds to nearest. In
   round-to-zero mode, inexact emulated results are often one ulp too
   large.

4. The handler clears the sticky FPSCR flags after emulating, losing
   every exception raised earlier.

5. The check for enabled exceptions compares the enable bits with the
   wrong cause bits, so an exception raised by the emulation never
   delivers SIGFPE, even when the task enabled its trap.

6. fsqrt is not emulated at all, so fsqrt of a subnormal kills the
   task with SIGFPE, in single and double precision.

None of this shows up under QEMU: its SH-4 model never raises the FPU
error exception and computes subnormal results directly, so this code
only runs on real hardware. That also makes QEMU a useful reference:
for every case below that the FPU handles itself (no emulation), the
hardware and QEMU agree.

Patches 1-5 are fixes for stable; patch 6 adds emulation that never
existed. Single-precision fmac with a subnormal operand is not emulated
either and still raises SIGFPE; this series does not address it. The
emulation also leaves the FPU error cause bit set in FPSCR after an
emulated instruction; that is unchanged.

Testing, on an SH7751R (I-O DATA LANDISK) with v7.4-rc6+
(e1a93c191830) plus this series:

- The reproducers below raise SIGFPE before the series and give the
  expected results after it.
- fcnvds of a subnormal from each of DR0..DR14 gives +0.0 in FPUL with
  the inexact and underflow flags set.
- fsqrt was compared bit for bit with the hardware fsqrt of the same
  operand scaled exactly into the normal range, for all 2^23-1 single
  precision subnormals and 1,000,000 random double precision
  subnormals: no mismatches.
- The same static binaries were run on the board and under qemu-sh4
  (QEMU 10.0.13), and the results, IEEE flags and signals compared:
  - 2000 random subnormal operands each of fadd, fsub, fmul, fdiv
    (single and double), fcnvds, fcnvsd and fsqrt, in both rounding
    modes: 56000 cases, no mismatches (5814 before patch 3);
  - fadd, fsub, fmul and fdiv of subnormals with 0, -0, +-inf, NaNs,
    the largest and smallest normals and other subnormals, both
    orders, both rounding modes, with the flags clear and all set
    beforehand: 5120 cases, no mismatches (2280 before the series).
- With feenableexcept(), emulated instructions raising inexact,
  underflow, overflow, invalid and divide-by-zero deliver SIGFPE (the
  first three did not before patch 5), and one raising no enabled
  exception does not.
- An emulated fsqrt or fcnvds in the delay slot of bra, bsr, jmp, jsr,
  rts, braf, bsrf, bt/s and bf/s (taken and not taken) gives the right
  result and continues at the right place.

The bugs were reproduced and the fixes written with the help of an AI
coding assistant (Claude). I have reviewed the changes, and the testing
above was run on the hardware.

fcnvds reproducer (gcc -O2), "./a.out 0 3ff0000000000000":
before: Floating point exception
after:  other in dr0=3ff0000000000000: ok 0 fpscr 000a300c

  #include <stdio.h>
  #include <stdlib.h>
  #include <string.h>
  static unsigned fpscr(void) { unsigned v; __asm__ volatile("sts fpscr, %0" : "=r"(v)); return v; }
  static double mk(unsigned long long b) { double d; memcpy(&d, &b, 8); return d; }
  int main(int argc, char** argv) {
    double sub = mk(1), other = mk(strtoull(argv[2], 0, 16));
    float f;
    int k = atoi(argv[1]);
    register double r8 __asm__("dr8") = sub;
    if (k == 0) { register double o __asm__("dr0") = other; __asm__ volatile("fcnvds dr8, fpul\n\tfsts fpul, %0" : "=f"(f) : "d"(r8), "d"(o) : "fpul"); }
    if (k == 2) { register double o __asm__("dr2") = other; __asm__ volatile("fcnvds dr8, fpul\n\tfsts fpul, %0" : "=f"(f) : "d"(r8), "d"(o) : "fpul"); }
    printf("other in dr%d=%s: ok %g fpscr %08x\n", k, argv[2], f, fpscr());
    return 0;
  }

fsqrt reproducer (gcc -O2):
before: Floating point exception
after:  fsqrt ok 2.22276e-162

  #include <stdio.h>
  #include <string.h>
  int main(void) {
    volatile double d; unsigned long long b = 1; memcpy((void*)&d, &b, 8);
    double x = d, r;
    __asm__ volatile("fsqrt %0" : "=d"(r) : "0"(x));   /* PR=1: fsqrt DRn */
    printf("fsqrt ok %g\n", r);
    return 0;
  }

Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
Colton Pawielski (6):
      sh: fpu: Decode the source register of fcnvds correctly
      sh: fpu: Return an exact infinity from float32_mul() and float64_mul()
      sh: fpu: Take the rounding mode from FPSCR.RM
      sh: fpu: Keep the sticky FPSCR flags across an emulated instruction
      sh: fpu: Signal enabled exceptions raised by an emulated instruction
      sh: fpu: Emulate fsqrt with a subnormal operand

 arch/sh/include/cpu-sh4/cpu/fpu.h  |   2 +-
 arch/sh/kernel/cpu/sh4/fpu.c       |  46 ++++++++--
 arch/sh/kernel/cpu/sh4/softfloat.c | 169 ++++++++++++++++++++++++++++++++++++-
 3 files changed, 205 insertions(+), 12 deletions(-)
---
base-commit: e1a93c1918306748a44cba93fdb3acc0cbfc2c68
change-id: 20261215-upstream-sh-fpu-emu-3070eea76e35

Best regards,
-- 
Colton Pawielski <colton.pawielski@gmail.com>

