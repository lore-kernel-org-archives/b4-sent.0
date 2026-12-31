From: Han Gao <gaohan@iscas.ac.cn>
Date: Thu, 31 Dec 2026 23:30:09 +0800
Subject: [PATCH] riscv: cpufeature: Disable Ssqosid when srmcfg is not
 accessible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-riscv-ssqosid-probe-v1-1-0de6118995a2@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIAAB1NmsC/x3MMQqAMAxA0atIZgO20iJeRRxsjZrFagIilN7d4
 viG/zMoCZPC2GQQelg5nRWmbSAey7kT8loNtrPe2N6gsMYHVe+kvOIlKRC6EOJgN+8MOajlJbT
 x+1+nuZQPMo1IT2UAAAA=
X-Change-ID: 20261231-riscv-ssqosid-probe-5bbc82f651e5
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Drew Fustini <fustini@kernel.org>, 
 =?utf-8?q?Kornel_Dul=C4=99ba?= <mindal@semihalf.com>
Cc: Han Gao <rabenda.cn@gmail.com>, linux-riscv@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798731015; l=2637;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=odrNpdaPYW7pmZl/DZ1AH96dHqZlkuMM4xRRtNqqD+Y=;
 b=EpM8xGQnbbAfDHeEH1ptOl2HO94FzmYfqu/rjzlr30dkPI3evhJ6NTX4uYJgEuHJ7ycdiDjoR
 VDUj5vZ8oZfD583CbTJZ2WgZtT+qJycLb28AXKERKB4PXmfJfLql0Ke
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the firmware lists Ssqosid but S-mode cannot access srmcfg, the first
context switch panics:

  Oops - illegal instruction [#1]
  epc : __schedule+0x680/0x10a8
  badaddr: 0000000018169073 cause: 0000000000000002

Probe srmcfg on the boot hart and disable Ssqosid if the access traps.

Fixes: 326ba66db949 ("riscv: Add support for srmcfg CSR from Ssqosid extension")
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
Tested on Lanxin LX500, and in QEMU with ssqosid added to riscv,isa-extensions.
---
 arch/riscv/kernel/cpufeature.c | 19 ++++++++++++++++++-
 1 file changed, 18 insertions(+), 1 deletion(-)

diff --git a/arch/riscv/kernel/cpufeature.c b/arch/riscv/kernel/cpufeature.c
index 42abd59c2cca5e49209949fe8108c61636a0bc64..1c02e36e6b6dba0ba44a07e4e7dec4f942f42f8c 100644
--- a/arch/riscv/kernel/cpufeature.c
+++ b/arch/riscv/kernel/cpufeature.c
@@ -17,6 +17,7 @@
 #include <linux/of.h>
 #include <asm/acpi.h>
 #include <asm/alternative.h>
+#include <asm/asm-extable.h>
 #include <asm/bugs.h>
 #include <asm/cacheflush.h>
 #include <asm/cpufeature.h>
@@ -384,6 +385,22 @@ static int riscv_ext_ssccfg_validate(const struct riscv_isa_ext_data *data,
 	return -EPROBE_DEFER;
 }
 
+static int riscv_ext_ssqosid_validate(const struct riscv_isa_ext_data *data,
+				      const unsigned long *isa_bitmap)
+{
+	/* Firmware may list Ssqosid without setting mstateen0.SRMCFG */
+	asm goto("1:	csrr	t0, " __stringify(CSR_SRMCFG) "\n"
+		 "2:	csrw	" __stringify(CSR_SRMCFG) ", t0\n"
+		 _ASM_EXTABLE(1b, %l[fault])
+		 _ASM_EXTABLE(2b, %l[fault])
+		 : : : "t0" : fault);
+
+	return 0;
+fault:
+	pr_warn_once("Ssqosid detected in ISA string, disabling as srmcfg is not accessible\n");
+	return -EINVAL;
+}
+
 static const unsigned int riscv_zk_sub_exts[] = {
 	RISCV_ISA_EXT_ZBKB,
 	RISCV_ISA_EXT_ZBKC,
@@ -689,7 +706,7 @@ const struct riscv_isa_ext_data riscv_isa_ext[] = {
 	__RISCV_ISA_EXT_DATA(sscofpmf, RISCV_ISA_EXT_SSCOFPMF),
 	__RISCV_ISA_EXT_DATA(sscsrind, RISCV_ISA_EXT_SSCSRIND),
 	__RISCV_ISA_EXT_SUPERSET(ssnpm, RISCV_ISA_EXT_SSNPM, riscv_xlinuxenvcfg_exts),
-	__RISCV_ISA_EXT_DATA(ssqosid, RISCV_ISA_EXT_SSQOSID),
+	__RISCV_ISA_EXT_DATA_VALIDATE(ssqosid, RISCV_ISA_EXT_SSQOSID, riscv_ext_ssqosid_validate),
 	__RISCV_ISA_EXT_DATA(sstc, RISCV_ISA_EXT_SSTC),
 	__RISCV_ISA_EXT_DATA(svade, RISCV_ISA_EXT_SVADE),
 	__RISCV_ISA_EXT_DATA_VALIDATE(svadu, RISCV_ISA_EXT_SVADU, riscv_ext_svadu_validate),

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-riscv-ssqosid-probe-5bbc82f651e5

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

