From: Simon Meng <ghoker51@protonmail.com>
Date: Thu, 17 Dec 2026 21:18:56 +0800
Subject: [PATCH] arm: meson: enable caches before relocation on AXG
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-meson-axg-early-cache-v1-1-e9ac946a5ddd@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LM2olCGxq9inEx4BTGWDCgpqbp3
 QVdvp//3gqFs3CBU7dC5rcUSbGC2nXgAkXPKNfKoA/aKK1GtAPOXFJEWjwy5fsHHbnA2I9HQ9N
 ARrseqv7IPMnyS58vfy4ve2P3bL32sFQYbaboQptSFi9xP5NE2LYvivz8W5oAAAA=
X-Change-ID: 20261217-b4-meson-axg-early-cache-3796af4a62c3
To: u-boot@lists.u-boot-project.org
Cc: Neil Armstrong <neil.armstrong@linaro.org>, u-boot-amlogic@groups.io, 
 Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Simon Meng <ghoker51@protonmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4986;
 i=ghoker51@protonmail.com; s=lx06-pgp; h=from:subject:message-id;
 bh=Ixqx6ssXOjKtmNPWqKD5KDqgtZ9nZsgX7YVQwPyBARg=;
 b=owEBiQJ2/ZANAwAIAbb8b0UVDum0AcsmYgBrI+FAQ6/o+qPHb2uLEvvpC/xZDX/icOxjGVn+Q
 6aModH117+JAk8EAAEIADkWIQQqIafb7oLS167ZbQ62/G9FFQ7ptAUCayPhQBsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQtvxvRRUO6bRqVg/+OWYX9cf95y5MEN7djTAugfDSN2d5Ysz
 W/Dc+uAn2tqT6l9vUqm35IWbh8/wd9WylBZww7+atdWYaAnrgAO1uDpiDfBK3lnV+0S36Qdi4su
 z33AUShTQJjRDKYdDLA9Ta0D+hzZJSPdXC8iw4lc3/SqNXtQvXfsV1aIPSb8/foSDL0KK3w+wEt
 nGQytq2Lso7LjhAElGzGLwDCKMhqz6Yxy5hfm3C6IIjXhqk4DaUx4DBi7RHCUmeiSGv7EKKETaA
 VEAGplBnJznRQ/pwiISxBHDIfRytZKog3pN/pKnidIecLRGfUTbCAH34FxV35Vw2t4z0g4x2S8q
 xYIO0vnV2F9/UbBnLTBrcGsF955R3b0b/JwU1isU5JKiAzx+WBxIBGQhY+e/Ig4btq1DGeYzeEi
 JEyttTz5H3fEzyecJj207jivV1D6Eij3iNxa0FjQk3ntwIaZ9wlP6t8s7pm7sebx7cJSzkhdpzi
 gFiEOrRi6Bjgz1ixIKqAj5Zu7Apweu3wOPQnmc41AZFWvUmcYzLQ+rEL1fI2Zh0payg3HB5MzwC
 VygIlvxpDted+vfvZIlKtd9ocuQE11EnYO0cNPtwL3GRyVLqFzrVyUJ2iVncrNfBl10WLruM/MT
 rYZquzvXyd87CjWlHz1lv0fkTtLog5MPrcL4XDR807QsTlAHOsas=
X-Developer-Key: i=ghoker51@protonmail.com; a=openpgp;
 fpr=2A21A7DBEE82D2D7AED96D0EB6FC6F45150EE9B4
X-Endpoint-Received: by B4 Relay for ghoker51@protonmail.com/lx06-pgp with auth_id=1910
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Meson AXG, driver model initialization and serial console setup
walk the flat device tree with caches off. On a Xiaomi LX06, the
serial driver looks up its baud clock during probe and each time it
sets the baud rate. Each lookup visits 920 nodes across three linear
phandle searches in a tree of 333 nodes.

Enable the caches before driver model initialization. Allocate the
temporary translation tables from the early malloc arena and rebuild
them at the reserved address after relocation. Skip early setup if
space is tight. Also skip it for VA-only cache maintenance since
arm_reserve_mmu() changes tlb_addr before the early cache flush.

Increase the AXG early malloc default from 8 to 40 KiB to cover the
24 KiB table allocation, alignment and existing users. This keeps the
arena above the relocation destination even on the 512 MiB JetHub
J100, where the initial stack starts at the top of RAM.

Tests on a Xiaomi LX06 (A113X, 128 MiB) used U-Boot v2026.10 with
board-specific patches. Both images were chain-loaded with caches
off and used the same DTB and early malloc size. The median interval
between the board_init_f and board_init_r bootstage marks dropped
from 1429.3 ms to 33.5 ms (five runs without early caches, six with
them). This includes relocation and rebuilding the tables. The median
dm_f time dropped from 183.8 ms to 3.2 ms.

Signed-off-by: Simon Meng <ghoker51@protonmail.com>
---
 arch/arm/mach-meson/Kconfig        | 15 +++++++++++++
 arch/arm/mach-meson/Makefile       |  1 +
 arch/arm/mach-meson/board-common.c |  2 +-
 arch/arm/mach-meson/cache.c        | 46 ++++++++++++++++++++++++++++++++++++++
 4 files changed, 63 insertions(+), 1 deletion(-)

diff --git a/arch/arm/mach-meson/Kconfig b/arch/arm/mach-meson/Kconfig
index 91d1e834..d67f73f7 100644
--- a/arch/arm/mach-meson/Kconfig
+++ b/arch/arm/mach-meson/Kconfig
@@ -79,7 +79,22 @@ endchoice
 config SYS_SOC
 	default "meson"
 
+config MESON_EARLY_CACHE
+	bool "Enable caches before relocation"
+	depends on MESON_AXG && SYS_MALLOC_F && !SYS_DCACHE_OFF
+	# arm_reserve_mmu() changes tlb_addr before the early cache flush.
+	depends on !CMO_BY_VA_ONLY
+	select ARCH_CPU_INIT
+	default y
+	help
+	  Speed up driver probing and flat device tree lookups by enabling
+	  caches before relocation. Allocate temporary translation tables
+	  from the early malloc pool until the final tables are available.
+
 config SYS_MALLOC_F_LEN
+	# Leave the low 24 KiB of the last 64 KiB for the final AXG tables
+	# when the initial stack starts at the top of RAM (512 MiB J100).
+	default 0xa000 if MESON_EARLY_CACHE
 	default 0x2000
 
 config SYS_VENDOR
diff --git a/arch/arm/mach-meson/Makefile b/arch/arm/mach-meson/Makefile
index 2157c35c..7cb26c5f 100644
--- a/arch/arm/mach-meson/Makefile
+++ b/arch/arm/mach-meson/Makefile
@@ -3,6 +3,7 @@
 # Copyright (c) 2016 Beniamino Galvani <b.galvani@gmail.com>
 
 obj-y += board-common.o sm.o board-info.o capsule.o
+obj-$(CONFIG_MESON_EARLY_CACHE) += cache.o
 obj-$(CONFIG_MESON_GX) += board-gx.o
 ifeq ($(CONFIG_SPL_BUILD),y)
 obj-$(CONFIG_MESON_GXBB) += dram-gxbb.o
diff --git a/arch/arm/mach-meson/board-common.c b/arch/arm/mach-meson/board-common.c
index c34b81e5..5bfb743e 100644
--- a/arch/arm/mach-meson/board-common.c
+++ b/arch/arm/mach-meson/board-common.c
@@ -45,7 +45,7 @@ int dram_init(void)
 	if (len < sizeof(*val) * 2)
 		return -EINVAL;
 
-	/* Use unaligned access since cache is still disabled */
+	/* The FDT property may only be aligned to 4 bytes. */
 	gd->ram_size = get_unaligned_be64(&val[1]);
 
 	return 0;
diff --git a/arch/arm/mach-meson/cache.c b/arch/arm/mach-meson/cache.c
new file mode 100644
index 00000000..2d182e18
--- /dev/null
+++ b/arch/arm/mach-meson/cache.c
@@ -0,0 +1,46 @@
+// SPDX-License-Identifier: GPL-2.0+
+
+#include <cpu_func.h>
+#include <init.h>
+#include <malloc.h>
+#include <asm/cache.h>
+#include <asm/global_data.h>
+#include <asm/system.h>
+#include <asm/armv8/mmu.h>
+#include <linux/sizes.h>
+
+DECLARE_GLOBAL_DATA_PTR;
+
+int arch_cpu_init(void)
+{
+	ulong size;
+	void *table;
+
+	/* Allow for alignment and leave 8 KiB for pre-relocation drivers. */
+	size = PGTABLE_SIZE;
+	if (gd->malloc_limit - gd->malloc_ptr < size + PAGE_SIZE + SZ_8K)
+		return 0;
+
+	table = memalign(PAGE_SIZE, size);
+	if (!table)
+		return 0;
+
+	gd->arch.tlb_addr = (ulong)table;
+	gd->arch.tlb_size = size;
+	icache_enable();
+	dcache_enable();
+
+	return 0;
+}
+
+void enable_caches(void)
+{
+	/* Rebuild the tables at the address selected by arm_reserve_mmu(). */
+	if (gd->arch.tlb_fillptr) {
+		dcache_disable();
+		gd->arch.tlb_fillptr = 0;
+	} else {
+		icache_enable();
+	}
+	dcache_enable();
+}

---
base-commit: 05ef32987d314efbc811b99c6bf53815cf192727
change-id: 20261217-b4-meson-axg-early-cache-3796af4a62c3

Best regards,
--  
Simon Meng <ghoker51@protonmail.com>

