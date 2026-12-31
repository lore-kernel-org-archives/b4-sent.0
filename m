From: Igor Velkov <iav@iav.lv>
Date: Thu, 31 Dec 2026 03:42:19 +0000
Subject: [PATCH] riscv: Fix loading of modules with assembly files when
 built with Clang
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-riscv-module-asm-norelax-v1-1-90d2f55393b3@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqEMAwAwK9IzgZs7Qr1K+Kh2uwa0FYSFEH8u
 2WPc5kblIRJoa9uEDpZOacCU1cwLyH9CDkWg21sZ2xrcHIorPOJW47HShh0w5SF1nBhbBvvzaf
 zzjsowy705eu/D+PzvJ3JJkBtAAAA
X-Change-ID: 20261231-b4-riscv-module-asm-norelax-d30991569494
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>, 
 Ben Dooks <ben.dooks@codethink.co.uk>, Bin Meng <bmeng.cn@gmail.com>
Cc: linux-riscv@lists.infradead.org, llvm@lists.linux.dev, 
 Palmer Dabbelt <palmer@rivosinc.com>, stable@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1976; i=iav@iav.lv;
 h=from:subject:message-id; bh=g0f/FTBxkSfPrcokYFGfjRyptBPV1cobl1h1RT17QiI=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmm52VfVV14FLrl465w4Sf1TCyFzf9fsBRdevZPZq1C1
 +tZdQJhHSUsDGJcDLJiiiwTDmncylhy9a+/h/kDmDmsTCBDGLg4BWAiqlIM//RYGVNbHj0qZl7h
 WyFlvzwn5vm23xNnrGeem+T+ze1z33mG7yl1h5lnJt49qnxCPS9Wx7jgUTl7+c9/Ngm1uR8X3zD
 nAgA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With its integrated assembler, Clang rejects -Wa,-mno-relax, so as-option
drops it, and the assembly files of modules are built with linker
relaxation enabled. The module loader then refuses the module:

  xor: The unexpected relocation type 'R_RISCV_ALIGN' from PC = ...

The vector crypto modules have been affected since 6.9. Since commit
5265d55b2146 ("riscv: move the XOR code to lib/raid/") so is xor.ko, and
with it btrfs.ko.

Fall back to plain -mno-relax, which Clang accepts. Keep -Wa,-mno-relax
for GCC: before version 12 it does not pass -mno-relax to the assembler.

Found when building the Armbian riscv64 kernel with Clang. Tested in QEMU
with Clang 21: xor.ko and btrfs.ko load. With GCC 11 and 15, xor.o is
built with the same option as before.

Fixes: c1f6eff304e4 ("riscv: add as-options for modules with assembly compontents")
Cc: stable@vger.kernel.org # 6.9+
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/riscv/Makefile | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/arch/riscv/Makefile b/arch/riscv/Makefile
index 44f5a439741a..61af85afe03b 100644
--- a/arch/riscv/Makefile
+++ b/arch/riscv/Makefile
@@ -107,7 +107,9 @@ KBUILD_CFLAGS += $(call as-option,-Wa$(comma)-mno-arch-attr)
 KBUILD_AFLAGS += $(call as-option,-Wa$(comma)-mno-arch-attr)
 
 KBUILD_CFLAGS_MODULE += $(call cc-option,-mno-relax)
-KBUILD_AFLAGS_MODULE += $(call as-option,-Wa$(comma)-mno-relax)
+# Clang's integrated assembler rejects -Wa,-mno-relax, GCC before 12 does not
+# pass -mno-relax to the assembler.
+KBUILD_AFLAGS_MODULE += $(call as-option,-Wa$(comma)-mno-relax,-mno-relax)
 
 # GCC versions that support the "-mstrict-align" option default to allowing
 # unaligned accesses.  While unaligned accesses are explicitly allowed in the

---
base-commit: f6288ceeb7ead6bd9f528a9e4c7523ece423cd50
change-id: 20261231-b4-riscv-module-asm-norelax-d30991569494

Best regards,
-- 
Igor Velkov <iav@iav.lv>

