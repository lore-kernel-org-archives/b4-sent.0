From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Tue, 15 Dec 2026 23:30:57 +0000
Subject: [PATCH 2/6] sh: fpu: Return an exact infinity from float32_mul()
 and float64_mul()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-upstream-sh-fpu-emu-v1-2-1700e70bfe12@gmail.com>
References: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
In-Reply-To: <20261215-upstream-sh-fpu-emu-v1-0-1700e70bfe12@gmail.com>
To: linux-sh@vger.kernel.org
Cc: Yoshinori Sato <ysato@users.sourceforge.jp>, 
 Rich Felker <dalias@libc.org>, 
 John Paul Adrian Glaubitz <glaubitz@physik.fu-berlin.de>, 
 Colton Pawielski <colton.pawielski@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797377455; l=2334;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=JbZVeTSm8/DIPHoLwEc0ZFrUTBeiNqvPp/wYX1BcimE=;
 b=46OfrOGqZyZ9hGRMp55vGHvXm78fIhpLBhWCt+2MwRMeux6N1+RjcnPQ1PXQ3VFHET473oke2
 zshpQcKi1pVC4Z5RNsUSeWwmtI2L4rOkYMsaTDXf0Owcxx5XeNSva9L
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When one operand of an emulated fmul is infinite and the other is
subnormal, float32_mul() and float64_mul() build the infinite result
with roundAndPackFloat32/64(zSign, 0xff/0x7ff, 0). The rounding
routines treat that exponent as an overflow: they raise the overflow
and inexact flags, and in round-to-zero mode return the largest finite
number instead of infinity. IEEE 754 defines the product of an
infinity and a nonzero finite number as an exact infinity, with no
flags raised.

Return packFloat32/64(zSign, 0xff/0x7ff, 0), as float32_div() and
float64_div() already do for an infinite dividend.

The emulation currently always rounds to nearest (the rounding mode is
read from the wrong FPSCR bits, fixed by the next patch), so today only
the spurious overflow and inexact flags show; with the rounding mode
read correctly, round-to-zero would also return the wrong value.

Tested on an SH7751R (I-O DATA LANDISK): fmul of a subnormal and an
infinity, in both precisions and both rounding modes, now gives
infinity with no flags raised, matching QEMU's SH-4 FPU.

Fixes: c8c0a1aba9fa ("sh: Support denormalization on SH-4 FPU.")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
 arch/sh/kernel/cpu/sh4/softfloat.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/sh/kernel/cpu/sh4/softfloat.c b/arch/sh/kernel/cpu/sh4/softfloat.c
index 42edf2e54e85430b1df930625cb0378d48711bc0..ef90928b592dd67c9448d75ffa3ae281423526a2 100644
--- a/arch/sh/kernel/cpu/sh4/softfloat.c
+++ b/arch/sh/kernel/cpu/sh4/softfloat.c
@@ -847,7 +847,7 @@ float32 float32_mul(float32 a, float32 b)
 		normalizeFloat32Subnormal(bSig, &bExp, &bSig);
 	}
 	if ((bExp == 0xff && bSig == 0) || (aExp == 0xff && aSig == 0))
-		return roundAndPackFloat32(zSign, 0xff, 0);
+		return packFloat32(zSign, 0xff, 0);
 
 	zExp = aExp + bExp - 0x7F;
 	aSig = (aSig | 0x00800000) << 7;
@@ -887,7 +887,7 @@ float64 float64_mul(float64 a, float64 b)
 		normalizeFloat64Subnormal(bSig, &bExp, &bSig);
 	}
 	if ((aExp == 0x7ff && aSig == 0) || (bExp == 0x7ff && bSig == 0))
-		return roundAndPackFloat64(zSign, 0x7ff, 0);
+		return packFloat64(zSign, 0x7ff, 0);
 
 	zExp = aExp + bExp - 0x3FF;
 	aSig = (aSig | 0x0010000000000000LL) << 10;

-- 
2.47.3

