From: Peter Favrholdt <linux@how.dk>
Date: Sat, 02 Jan 2027 17:38:51 +0100
Subject: [PATCH] irqchip/gic-v3-its: preserve Redistributor LPI tables and
 caches across hibernation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-gic-v3-its-hibernation-v1-1-4cc0f2d896ce@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz7WUhCGIq6AOxHXADKGKU1QJc
 XcCjG/4fwflLKzQNztk3kRlTRX21QDNY5oY5VMNzjhvrHE4CeHWohTFWQLnNJaaIMVIxnc2UvB
 Q42/mKP97PLwf6y8sTOW6wXGc+mSCsHoAAAA=
X-Change-ID: 20270102-gic-v3-its-hibernation-cffc0781fcb7
To: Marc Zyngier <maz@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>
Cc: Mark Rutland <mark.rutland@arm.com>, Radu Rendec <radu@rendec.net>, 
 Jiangtao Liu <liujiangtao@uniontech.com>, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798907930; l=18544;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=TYN2zlqLGGtR7b+TWdlJbjKXne9uUXd+dbv5cCoyTro=;
 b=cYRwal+JkMg21cFUk285EAWelY0n04LetaOoCrkWg+DwNuJ/Vj93s76D6TuCib6OlyCoao3Yu
 fGJi1EkfermCBGbZFRR65SxaxWRQph5gccwZvX5wgApX7P1mJYiO6Ky
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Across hibernation restore on arm64, the resume kernel initializes all
GICv3 Redistributors with its own LPI property and per-CPU pending table
physical addresses and sets GICR_CTLR.EnableLPIs before jumping into the
hibernated image.  Mainline its_restore_enable() restores GITS_*
registers, but leaves Redistributors pointing at the resume kernel's LPI
tables, skips INVALL for external collections (CID >= HCC), and does not
restore GICv4 GICR_VPROPBASER.

Furthermore, ARM GICv3 permits GICR_CTLR.EnableLPIs to be RES1 once set
(as on ARM GIC-700), preventing software from reprogramming
GICR_PROPBASER or GICR_PENDBASER after the resume kernel has enabled
LPIs.

Fix hibernation across both RES1 and clearable-EnableLPIs GICv3/v4
implementations:

1. Probe MADT/DT early in setup_arch() when an ITS is actually present,
   read GICD_TYPER to size the LPI property and per-CPU pending tables,
   reserve a deterministic bottom-up memblock range before
   KASLR-dependent allocations so both boots use identical table PAs,
   and register the range in LINUX_EFI_MEMRESERVE_TABLE for kexec.
2. Reconcile GICR_PROPBASER and GICR_PENDBASER on the local CPU in
   its_restore_enable() and on secondary CPUs in its_cpu_init_lpis(),
   reprogramming them when EnableLPIs is clearable if PAs ever differ.
3. Flush the restored LPI property table to PoC, issue INVALL for valid
   external boot-CPU collections (CID >= HCC), and restore GICv4.0/v4.1
   GICR_VPROPBASER across all CPUs.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 arch/arm64/kernel/setup.c          |   2 +
 drivers/irqchip/irq-gic-v3-its.c   | 358 +++++++++++++++++++++++++++++++++----
 include/linux/irqchip/arm-gic-v3.h |   6 +
 3 files changed, 331 insertions(+), 35 deletions(-)

diff --git a/arch/arm64/kernel/setup.c b/arch/arm64/kernel/setup.c
index a707deba6..c764326c7 100644
--- a/arch/arm64/kernel/setup.c
+++ b/arch/arm64/kernel/setup.c
@@ -33,6 +33,7 @@
 #include <linux/sched/task.h>
 #include <linux/scs.h>
 #include <linux/mm.h>
+#include <linux/irqchip/arm-gic-v3.h>
 
 #include <asm/acpi.h>
 #include <asm/fixmap.h>
@@ -357,6 +358,7 @@ void __init __no_sanitize_address setup_arch(char **cmdline_p)
 	init_bootcpu_ops();
 	smp_init_cpus();
 	smp_build_mpidr_hash();
+	its_init_hibernation_lpi_reserve();
 
 #ifdef CONFIG_ARM64_SW_TTBR0_PAN
 	/*
diff --git a/drivers/irqchip/irq-gic-v3-its.c b/drivers/irqchip/irq-gic-v3-its.c
index 86222ce8b..7d80991b5 100644
--- a/drivers/irqchip/irq-gic-v3-its.c
+++ b/drivers/irqchip/irq-gic-v3-its.c
@@ -38,6 +38,7 @@
 #include <linux/irqchip/arm-gic-v4.h>
 
 #include <asm/cputype.h>
+#include <asm/early_ioremap.h>
 #include <asm/exception.h>
 
 #include "irq-gic-common.h"
@@ -2281,6 +2282,8 @@ static struct page *its_allocate_prop_table(gfp_t gfp_flags)
 
 static void its_free_prop_table(struct page *prop_page)
 {
+	if (PageReserved(prop_page))
+		return;
 	its_free_pages(page_address(prop_page), get_order(LPI_PROPBASE_SZ));
 }
 
@@ -2319,6 +2322,170 @@ static int gic_reserve_range(phys_addr_t addr, unsigned long size)
 	return 0;
 }
 
+#ifdef CONFIG_HIBERNATION
+static phys_addr_t its_hib_lpi_pa __initdata;
+static phys_addr_t its_hib_lpi_size __initdata;
+static phys_addr_t its_hib_prop_sz __initdata;
+static phys_addr_t its_hib_pend_sz __initdata;
+static unsigned int its_hib_lpi_nr_cpus __initdata;
+
+#ifdef CONFIG_ACPI
+static phys_addr_t its_hib_gicd_pa __initdata;
+
+static int __init its_hib_madt_its_cb(union acpi_subtable_headers *header,
+				      const unsigned long end)
+{
+	struct acpi_madt_generic_translator *its =
+		(struct acpi_madt_generic_translator *)header;
+
+	return its->base_address ? 0 : -EINVAL;
+}
+
+static int __init its_hib_madt_gicd_cb(union acpi_subtable_headers *header,
+				       const unsigned long end)
+{
+	struct acpi_madt_generic_distributor *dist =
+		(struct acpi_madt_generic_distributor *)header;
+
+	if (dist->version >= ACPI_MADT_GIC_VERSION_V3 && dist->base_address)
+		its_hib_gicd_pa = dist->base_address;
+
+	return 0;
+}
+#endif
+
+static phys_addr_t __init its_hib_find_gicd_pa(void)
+{
+#ifdef CONFIG_ACPI
+	if (!acpi_disabled) {
+		if (acpi_table_parse_madt(ACPI_MADT_TYPE_GENERIC_TRANSLATOR,
+					  its_hib_madt_its_cb, 0) <= 0)
+			return 0;
+
+		its_hib_gicd_pa = 0;
+		acpi_table_parse_madt(ACPI_MADT_TYPE_GENERIC_DISTRIBUTOR,
+				      its_hib_madt_gicd_cb, 0);
+		return its_hib_gicd_pa;
+	}
+#endif
+#ifdef CONFIG_OF
+	for (struct device_node *np __free(device_node) =
+		of_find_compatible_node(NULL, NULL, "arm,gic-v3-its");
+	     np; np = of_find_compatible_node(np, NULL, "arm,gic-v3-its")) {
+		struct resource res;
+
+		if (!of_device_is_available(np) ||
+		    !of_property_read_bool(np, "msi-controller") ||
+		    !np->parent)
+			continue;
+
+		if (!of_address_to_resource(np->parent, 0, &res))
+			return res.start;
+	}
+#endif
+	return 0;
+}
+
+void __init its_init_hibernation_lpi_reserve(void)
+{
+	phys_addr_t gicd_pa, prop_sz, pend_sz, align, size;
+	phys_addr_t start, end, cand, pa = 0;
+	unsigned int nr_cpus;
+	void __iomem *gicd;
+	u32 typer, id_bits;
+	u64 i;
+
+	if (is_kdump_kernel())
+		return;
+
+	gicd_pa = its_hib_find_gicd_pa();
+	if (!gicd_pa)
+		return;
+
+	gicd = early_ioremap(gicd_pa, 16);
+	if (!gicd)
+		return;
+
+	typer = readl_relaxed(gicd + GICD_TYPER);
+	early_iounmap(gicd, 16);
+
+	if (!(typer & GICD_TYPER_LPIS))
+		return;
+
+	if (cpumask_empty(cpu_possible_mask))
+		return;
+	nr_cpus = cpumask_last(cpu_possible_mask) + 1;
+
+	id_bits = min_t(u32, GICD_TYPER_ID_BITS(typer), ITS_MAX_LPI_NRBITS);
+	prop_sz = ALIGN(BIT(id_bits), SZ_64K);
+	pend_sz = ALIGN(BIT(id_bits) / 8, SZ_64K);
+	size = prop_sz + (phys_addr_t)nr_cpus * pend_sz;
+	align = max_t(phys_addr_t, prop_sz, SZ_64K);
+
+	/*
+	 * On GICv3 implementations where GICR_CTLR.EnableLPIs is RES1 once set
+	 * (such as ARM GIC-700), the resume kernel locks GICR_PROPBASER and
+	 * per-CPU GICR_PENDBASER before swsusp_arch_resume() restores the
+	 * hibernated image. Reserve a deterministic bottom-up memblock range
+	 * before KASLR-dependent allocations so both boots use identical PAs.
+	 */
+	for_each_free_mem_range(i, NUMA_NO_NODE, MEMBLOCK_NONE, &start, &end, NULL) {
+		cand = ALIGN(start, align);
+		if (cand < end && end - cand >= size) {
+			pa = cand;
+			break;
+		}
+	}
+	if (!pa || memblock_reserve(pa, size))
+		return;
+
+	its_hib_lpi_pa = pa;
+	its_hib_lpi_size = size;
+	its_hib_prop_sz = prop_sz;
+	its_hib_pend_sz = pend_sz;
+	its_hib_lpi_nr_cpus = nr_cpus;
+}
+
+static struct page * __init its_hib_alloc_prop_table(void)
+{
+	struct page *page;
+
+	if (!its_hib_lpi_pa || its_hib_prop_sz != LPI_PROPBASE_SZ)
+		return NULL;
+
+	page = phys_to_page(its_hib_lpi_pa);
+	gic_reset_prop_table(page_address(page));
+	WARN_ON(gic_reserve_range(its_hib_lpi_pa, its_hib_lpi_size));
+	return page;
+}
+
+static struct page * __init its_hib_alloc_pending_table(unsigned int cpu)
+{
+	struct page *pend_page;
+
+	if (!its_hib_lpi_pa || cpu >= its_hib_lpi_nr_cpus ||
+	    its_hib_prop_sz != LPI_PROPBASE_SZ ||
+	    its_hib_pend_sz != LPI_PENDBASE_SZ)
+		return NULL;
+
+	pend_page = phys_to_page(its_hib_lpi_pa + its_hib_prop_sz +
+				 (phys_addr_t)cpu * its_hib_pend_sz);
+	memset(page_address(pend_page), 0, LPI_PENDBASE_SZ);
+	gic_flush_dcache_to_poc(page_address(pend_page), LPI_PENDBASE_SZ);
+	return pend_page;
+}
+#else
+static struct page * __init its_hib_alloc_prop_table(void)
+{
+	return NULL;
+}
+
+static struct page * __init its_hib_alloc_pending_table(unsigned int cpu)
+{
+	return NULL;
+}
+#endif
+
 static int __init its_setup_lpi_prop_table(void)
 {
 	if (gic_rdists->flags & RDIST_FLAGS_RD_TABLES_PREALLOCATED) {
@@ -2338,7 +2505,9 @@ static int __init its_setup_lpi_prop_table(void)
 		lpi_id_bits = min_t(u32,
 				    GICD_TYPER_ID_BITS(gic_rdists->gicd_typer),
 				    ITS_MAX_LPI_NRBITS);
-		page = its_allocate_prop_table(GFP_NOWAIT);
+		page = its_hib_alloc_prop_table();
+		if (!page)
+			page = its_allocate_prop_table(GFP_NOWAIT);
 		if (!page) {
 			pr_err("Failed to allocate PROPBASE\n");
 			return -ENOMEM;
@@ -2346,8 +2515,9 @@ static int __init its_setup_lpi_prop_table(void)
 
 		gic_rdists->prop_table_pa = page_to_phys(page);
 		gic_rdists->prop_table_va = page_address(page);
-		WARN_ON(gic_reserve_range(gic_rdists->prop_table_pa,
-					  LPI_PROPBASE_SZ));
+		if (!PageReserved(page))
+			WARN_ON(gic_reserve_range(gic_rdists->prop_table_pa,
+						  LPI_PROPBASE_SZ));
 	}
 
 	pr_info("GICv3: using LPI property table @%pa\n",
@@ -3015,6 +3185,7 @@ static int allocate_vpe_l1_table(void)
 
 out:
 	gicr_write_vpropbaser(val, vlpi_base + GICR_VPROPBASER);
+	gic_data_rdist()->vpropbaser = val & ~GICR_VPROPBASER_4_1_Z;
 	cpumask_set_cpu(smp_processor_id(), gic_data_rdist()->vpe_table_mask);
 
 	pr_debug("CPU%d: VPROPBASER = %llx %*pbl\n",
@@ -3054,6 +3225,8 @@ static struct page *its_allocate_pending_table(gfp_t gfp_flags)
 
 static void its_free_pending_table(struct page *pt)
 {
+	if (PageReserved(pt))
+		return;
 	its_free_pages(page_address(pt), get_order(LPI_PENDBASE_SZ));
 }
 
@@ -3101,7 +3274,9 @@ static int __init allocate_lpi_tables(void)
 	for_each_possible_cpu(cpu) {
 		struct page *pend_page;
 
-		pend_page = its_allocate_pending_table(GFP_NOWAIT);
+		pend_page = its_hib_alloc_pending_table(cpu);
+		if (!pend_page)
+			pend_page = its_allocate_pending_table(GFP_NOWAIT);
 		if (!pend_page) {
 			pr_err("Failed to allocate PENDBASE for CPU%d\n", cpu);
 			return -ENOMEM;
@@ -3153,39 +3328,42 @@ static u64 its_clear_vpend_valid(void __iomem *vlpi_base, u64 clr, u64 set)
 	return val;
 }
 
-static void its_cpu_init_lpis(void)
+static void its_cpu_restore_vpe_table(void)
 {
-	void __iomem *rbase = gic_data_rdist_rd_base();
-	struct page *pend_page;
-	phys_addr_t paddr;
-	u64 val, tmp;
+	u64 expected = gic_data_rdist()->vpropbaser;
+	void __iomem *vlpi_base;
+	u64 cur, vpend;
 
-	if (gic_data_rdist()->flags & RD_LOCAL_LPI_ENABLED)
+	if (!gic_rdists->has_vlpis)
 		return;
 
-	val = readl_relaxed(rbase + GICR_CTLR);
-	if ((gic_rdists->flags & RDIST_FLAGS_RD_TABLES_PREALLOCATED) &&
-	    (val & GICR_CTLR_ENABLE_LPIS)) {
-		/*
-		 * Check that we get the same property table on all
-		 * RDs. If we don't, this is hopeless.
-		 */
-		paddr = gicr_read_propbaser(rbase + GICR_PROPBASER);
-		paddr &= GENMASK_ULL(51, 12);
-		if (WARN_ON(gic_rdists->prop_table_pa != paddr))
-			add_taint(TAINT_CRAP, LOCKDEP_STILL_OK);
+	vlpi_base = gic_data_rdist_vlpi_base();
+	cur = gicr_read_vpropbaser(vlpi_base + GICR_VPROPBASER);
+	vpend = gicr_read_vpendbaser(vlpi_base + GICR_VPENDBASER);
+	if (gic_rdists->has_rvpeid)
+		cur &= ~GICR_VPROPBASER_4_1_Z;
 
-		paddr = gicr_read_pendbaser(rbase + GICR_PENDBASER);
-		paddr &= GENMASK_ULL(51, 16);
+	if (!(vpend & GICR_VPENDBASER_Valid) && cur == expected)
+		return;
 
-		WARN_ON(!gic_check_reserved_range(paddr, LPI_PENDBASE_SZ));
-		gic_data_rdist()->flags |= RD_LOCAL_PENDTABLE_PREALLOCATED;
+	if (vpend & GICR_VPENDBASER_Valid)
+		its_clear_vpend_valid(vlpi_base, 0,
+				      gic_rdists->has_rvpeid ?
+				      GICR_VPENDBASER_PendingLast : 0);
 
-		goto out;
+	if (gic_rdists->has_rvpeid && (cur & GICR_VPROPBASER_4_1_VALID)) {
+		gicr_write_vpropbaser(0, vlpi_base + GICR_VPROPBASER);
+		dsb(sy);
 	}
 
-	pend_page = gic_data_rdist()->pend_page;
-	paddr = page_to_phys(pend_page);
+	if (expected)
+		gicr_write_vpropbaser(expected, vlpi_base + GICR_VPROPBASER);
+	dsb(sy);
+}
+
+static void its_rd_program_lpi_tables(void __iomem *rbase, phys_addr_t pend_pa)
+{
+	u64 val, tmp;
 
 	/* set PROPBASE */
 	val = (gic_rdists->prop_table_pa |
@@ -3216,7 +3394,7 @@ static void its_cpu_init_lpis(void)
 	}
 
 	/* set PENDBASE */
-	val = (page_to_phys(pend_page) |
+	val = (pend_pa |
 	       GICR_PENDBASER_InnerShareable |
 	       GICR_PENDBASER_RaWaWb);
 
@@ -3236,6 +3414,101 @@ static void its_cpu_init_lpis(void)
 		val |= GICR_PENDBASER_nC;
 		gicr_write_pendbaser(val, rbase + GICR_PENDBASER);
 	}
+}
+
+static void its_cpu_reconcile_lpi_tables(void)
+{
+	void __iomem *rbase = gic_data_rdist_rd_base();
+	struct page *pend_page = gic_data_rdist()->pend_page;
+	u64 timeout = USEC_PER_SEC;
+	phys_addr_t pend_pa;
+	u64 prop, pend;
+	u32 ctlr;
+
+	if ((gic_rdists->flags & RDIST_FLAGS_RD_TABLES_PREALLOCATED) ||
+	    !(gic_data_rdist()->flags & RD_LOCAL_LPI_ENABLED) ||
+	    !rbase || !pend_page)
+		return;
+
+	pend_pa = page_to_phys(pend_page);
+	prop = gicr_read_propbaser(rbase + GICR_PROPBASER);
+	pend = gicr_read_pendbaser(rbase + GICR_PENDBASER);
+	ctlr = readl_relaxed(rbase + GICR_CTLR);
+
+	if (!(pend & GICR_PENDBASER_SHAREABILITY_MASK))
+		gic_flush_dcache_to_poc(page_address(pend_page),
+					LPI_PENDBASE_SZ);
+	else
+		dsb(ishst);
+
+	if ((ctlr & GICR_CTLR_ENABLE_LPIS) &&
+	    (prop & GENMASK_ULL(51, 12)) == gic_rdists->prop_table_pa &&
+	    (pend & GENMASK_ULL(51, 16)) == pend_pa &&
+	    (prop & GICR_PROPBASER_IDBITS_MASK) == (LPI_NRBITS - 1))
+		return;
+
+	if (ctlr & GICR_CTLR_ENABLE_LPIS) {
+		writel_relaxed(ctlr & ~GICR_CTLR_ENABLE_LPIS, rbase + GICR_CTLR);
+		dsb(sy);
+		while (readl_relaxed(rbase + GICR_CTLR) & GICR_CTLR_RWP) {
+			if (!timeout--) {
+				pr_err("GICv3: CPU%d: RWP timeout reconciling LPIs\n",
+				       smp_processor_id());
+				return;
+			}
+			udelay(1);
+		}
+		if (readl_relaxed(rbase + GICR_CTLR) & GICR_CTLR_ENABLE_LPIS) {
+			pr_err("GICv3: CPU%d: LPI table PA mismatch with RES1 EnableLPIs\n",
+			       smp_processor_id());
+			return;
+		}
+	}
+
+	its_rd_program_lpi_tables(rbase, pend_pa);
+	writel_relaxed(readl_relaxed(rbase + GICR_CTLR) | GICR_CTLR_ENABLE_LPIS,
+		       rbase + GICR_CTLR);
+	dsb(sy);
+}
+
+static void its_cpu_init_lpis(void)
+{
+	void __iomem *rbase = gic_data_rdist_rd_base();
+	struct page *pend_page;
+	phys_addr_t paddr;
+	u64 val;
+
+	if (gic_data_rdist()->flags & RD_LOCAL_LPI_ENABLED) {
+		its_cpu_reconcile_lpi_tables();
+		its_cpu_restore_vpe_table();
+		return;
+	}
+
+	val = readl_relaxed(rbase + GICR_CTLR);
+	if ((gic_rdists->flags & RDIST_FLAGS_RD_TABLES_PREALLOCATED) &&
+	    (val & GICR_CTLR_ENABLE_LPIS)) {
+		/*
+		 * Check that we get the same property table on all
+		 * RDs. If we don't, this is hopeless.
+		 */
+		paddr = gicr_read_propbaser(rbase + GICR_PROPBASER);
+		paddr &= GENMASK_ULL(51, 12);
+		if (WARN_ON(gic_rdists->prop_table_pa != paddr))
+			add_taint(TAINT_CRAP, LOCKDEP_STILL_OK);
+
+		paddr = gicr_read_pendbaser(rbase + GICR_PENDBASER);
+		paddr &= GENMASK_ULL(51, 16);
+
+		WARN_ON(!gic_check_reserved_range(paddr, LPI_PENDBASE_SZ));
+		gic_data_rdist()->flags |= RD_LOCAL_PENDTABLE_PREALLOCATED;
+
+		goto out;
+	}
+
+	pend_page = gic_data_rdist()->pend_page;
+	paddr = page_to_phys(pend_page);
+
+	its_rd_program_lpi_tables(rbase, paddr);
 
 	/* Enable LPIs */
 	val = readl_relaxed(rbase + GICR_CTLR);
@@ -3257,6 +3530,7 @@ static void its_cpu_init_lpis(void)
 		pr_debug("GICv4: CPU%d: Init IDbits to 0x%llx for GICR_VPROPBASER\n",
 			smp_processor_id(), val);
 		gicr_write_vpropbaser(val, vlpi_base + GICR_VPROPBASER);
+		gic_data_rdist()->vpropbaser = val;
 
 		/*
 		 * Also clear Valid bit of GICR_VPENDBASER, in case some
@@ -5055,8 +5329,19 @@ static void its_restore_enable(void *data)
 	struct its_node *its;
 	int ret;
 
+	if (gic_rdists->prop_table_va) {
+		if (gic_rdists->flags & RDIST_FLAGS_PROPBASE_NEEDS_FLUSHING)
+			gic_flush_dcache_to_poc(gic_rdists->prop_table_va,
+						LPI_PROPBASE_SZ);
+		else
+			dsb(ishst);
+	}
+	its_cpu_reconcile_lpi_tables();
+
 	raw_spin_lock(&its_lock);
 	list_for_each_entry(its, &its_nodes, entry) {
+		struct its_collection *col =
+			&its->collections[smp_processor_id()];
 		void __iomem *base;
 		int i;
 
@@ -5099,15 +5384,18 @@ static void its_restore_enable(void *data)
 		writel_relaxed(its->ctlr_save, base + GITS_CTLR);
 
 		/*
-		 * Reinit the collection if it's stored in the ITS. This is
-		 * indicated by the col_id being less than the HCC field.
-		 * CID < HCC as specified in the GIC v3 Documentation.
+		 * Reinit the collection if it's stored in the ITS (CID < HCC).
+		 * External collections survive in the restored BASER table and
+		 * only need INVALL to reload the boot Redistributor's LPI cache.
 		 */
-		if (its->collections[smp_processor_id()].col_id <
-		    GITS_TYPER_HCC(gic_read_typer(base + GITS_TYPER)))
+		if (col->col_id < GITS_TYPER_HCC(gic_read_typer(base + GITS_TYPER)))
 			its_cpu_init_collection(its);
+		else if (col->target_address != ~0ULL && valid_col(col))
+			its_send_invall(its, col);
 	}
 	raw_spin_unlock(&its_lock);
+
+	its_cpu_restore_vpe_table();
 }
 
 static const struct syscore_ops its_syscore_ops = {
@@ -5489,7 +5777,7 @@ static int its_cpu_memreserve_lpi(unsigned int cpu)
 	if (gic_data_rdist()->flags & RD_LOCAL_PENDTABLE_PREALLOCATED) {
 		its_free_pending_table(pend_page);
 		gic_data_rdist()->pend_page = NULL;
-	} else {
+	} else if (!PageReserved(pend_page)) {
 		phys_addr_t paddr = page_to_phys(pend_page);
 		WARN_ON(gic_reserve_range(paddr, LPI_PENDBASE_SZ));
 	}
diff --git a/include/linux/irqchip/arm-gic-v3.h b/include/linux/irqchip/arm-gic-v3.h
index ea5fd2374..40e2a2a7b 100644
--- a/include/linux/irqchip/arm-gic-v3.h
+++ b/include/linux/irqchip/arm-gic-v3.h
@@ -621,6 +621,7 @@ struct rdists {
 		u64             flags;
 		cpumask_t	*vpe_table_mask;
 		void		*vpe_l1_base;
+		u64		vpropbaser;
 	} __percpu		*rdist;
 	phys_addr_t		prop_table_pa;
 	void			*prop_table_va;
@@ -636,6 +637,11 @@ struct rdists {
 
 struct irq_domain;
 struct fwnode_handle;
+#if defined(CONFIG_ARM_GIC_V3_ITS) && defined(CONFIG_HIBERNATION)
+void __init its_init_hibernation_lpi_reserve(void);
+#else
+static inline void its_init_hibernation_lpi_reserve(void) { }
+#endif
 int __init its_lpi_memreserve_init(void);
 int its_cpu_init(void);
 int its_init(struct fwnode_handle *handle, struct rdists *rdists,

---
base-commit: 7161004595a766697526af856704f9cebad77ff6
change-id: 20270102-gic-v3-its-hibernation-cffc0781fcb7

Best regards,
--  
Peter Favrholdt <linux@how.dk>

