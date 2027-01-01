From: Han Gao <gaohan@iscas.ac.cn>
Date: Sat, 02 Jan 2027 03:12:30 +0800
Subject: [PATCH v2] riscv: cpufeature: Disable Ssqosid when srmcfg is not
 accessible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-riscv-ssqosid-probe-v2-1-81cede590a87@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIAJ36N2sC/32NQQ6DMAwEv4J8rhFOFQQ99R8VhxBM8YXQGEWtU
 P7elAf0OKvd2QOUo7DCrTogchKVsBYwlwr84tYno0yFwTSmJXMljKI+oeorqEy4xTAy2nH0nZl
 bS2yhLLfIs7xP62MovIjuIX7Ok0S/9L8vERI2E7dEXd9bZ+6l5LR2vvYrDDnnL9I7c/y4AAAA
X-Change-ID: 20261231-riscv-ssqosid-probe-5bbc82f651e5
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Drew Fustini <fustini@kernel.org>, 
 =?utf-8?q?Kornel_Dul=C4=99ba?= <mindal@semihalf.com>
Cc: Han Gao <rabenda.cn@gmail.com>, linux-riscv@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798830750; l=3695;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=8Kq7aXpJLVOAuHjTY2t/evUlfvbdK6lcrYn5sg9LIVQ=;
 b=zmDK3qsvXQkATMe05reKny/FrDHtCmE3Vw+uBbd2Qm/9KrzTp5f/reKVNVlFJ79eUCWEKVLTx
 a7yF2eC0ooWCeMLWyGt+Pv/UrfaRmLiThizCJ3zxPuTHhVQAZ9pO6od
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
The probe relies on exception fixups, so make RISCV_ISA_SSQOSID depend
on MMU.

Fixes: 326ba66db949 ("riscv: Add support for srmcfg CSR from Ssqosid extension")
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
Tested on Lanxin LX500, and in QEMU with ssqosid added to riscv,isa-extensions.
---
Changes in v2:
- Make RISCV_ISA_SSQOSID depend on MMU and only probe when it is enabled,
  fixes the !MMU build (kernel test robot)
- Link to v1: https://lore.kernel.org/r/20261231-riscv-ssqosid-probe-v1-1-0de6118995a2@iscas.ac.cn
---
 arch/riscv/Kconfig             |  2 +-
 arch/riscv/kernel/cpufeature.c | 27 ++++++++++++++++++++++++++-
 2 files changed, 27 insertions(+), 2 deletions(-)

diff --git a/arch/riscv/Kconfig b/arch/riscv/Kconfig
index 5d1bab5ff33166ce49de0b78e212315255757a77..cf6e39cd26898fd24e58daa40720aede274ecedc 100644
--- a/arch/riscv/Kconfig
+++ b/arch/riscv/Kconfig
@@ -592,7 +592,7 @@ config RISCV_ISA_SVNAPOT
 
 config RISCV_ISA_SSQOSID
 	bool "Ssqosid extension support for supervisor mode Quality of Service ID"
-	depends on 64BIT
+	depends on 64BIT && MMU
 	default n
 	help
 	  Adds support for the Ssqosid ISA extension (Supervisor-mode
diff --git a/arch/riscv/kernel/cpufeature.c b/arch/riscv/kernel/cpufeature.c
index 42abd59c2cca5e49209949fe8108c61636a0bc64..33018a11a39f37479f66222547123553fe8909b4 100644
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
@@ -384,6 +385,30 @@ static int riscv_ext_ssccfg_validate(const struct riscv_isa_ext_data *data,
 	return -EPROBE_DEFER;
 }
 
+#ifdef CONFIG_RISCV_ISA_SSQOSID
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
+#else
+static int riscv_ext_ssqosid_validate(const struct riscv_isa_ext_data *data,
+				      const unsigned long *isa_bitmap)
+{
+	return 0;
+}
+#endif
+
 static const unsigned int riscv_zk_sub_exts[] = {
 	RISCV_ISA_EXT_ZBKB,
 	RISCV_ISA_EXT_ZBKC,
@@ -689,7 +714,7 @@ const struct riscv_isa_ext_data riscv_isa_ext[] = {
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

