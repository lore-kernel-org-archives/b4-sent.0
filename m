From: Jez Ng <jez@sfcompute.com>
Date: Tue, 22 Dec 2026 00:27:03 +0000
Subject: [PATCH v2] thermal: intel: hfi: Disable HFI left enabled by a
 previous kernel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-hfi-kexec-v2-1-beb4b65626f3@sfcompute.com>
X-B4-Tracking: v=1; b=H4sIANbDKWsC/02Nyw6CMBBFf4XM2ppSy0NW/odhYctURiMlbSEY0
 n+3YExc3Zzk5NwVPDpCD022gsOZPNkhgThkoPvbcEdGXWIQXJQ5FxXrDbEnLqgZVlqqyhS1VAj
 JHx0aWvbWtf2yn9QDddgCm9GTD9a997M537xft/7rzjnj7FyU4iQ7bZRQF2+0fY1TwGNaaGOMH
 9zVwHW4AAAA
X-Change-ID: 20261027-hfi-kexec-e7c4b7f584be
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Ricardo Neri <ricardo.neri-calderon@linux.intel.com>, 
 Len Brown <len.brown@intel.com>, 
 Stanislaw Gruszka <stanislaw.gruszka@linux.intel.com>
Cc: "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, 
 linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Jez Ng <jez@sfcompute.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797899223; l=8551;
 i=jez@sfcompute.com; s=20261027; h=from:subject:message-id;
 bh=p1kRwbPkEI2ZhkLxnyu3TVklMLfd7mwZVmaXKLEHJro=;
 b=/55jQgNleaCek0OHQRb3XMHgTFRLzt6zMkFCLfBRpirr0pl0t/A989y1dUleX7xGYM8C/Lz3Z
 abwVoy2o8mJCS8OQ/I+Nz+PjPQUqKe924xvH/hPi7RCVuRUKhaI0UMK
X-Developer-Key: i=jez@sfcompute.com; a=ed25519;
 pk=e8QxvBomwv96udVoo4EZvgPDtnl1YbPysb3vNdKi8JA=
X-Endpoint-Received: by B4 Relay for jez@sfcompute.com/20261027 with auth_id=1337
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit b33f3d2677b8 ("thermal: intel: hfi: Enable HFI only when
required"), the kernel only programs HFI when a thermal netlink client
subscribes to events. Before that, the first CPU of each package to come
online wrote a fresh table address and enabled HFI, which replaced any
setup a previous kernel left behind.

Now, if the previous kernel left HFI enabled, for example across kexec,
nothing touches it. Hardware keeps writing updates into the previous
kernel's table, which is free memory in this kernel and can be allocated
for anything. On dual-socket Sapphire Rapids systems kexec'ing from a 6.1
kernel into 7.0, these writes corrupted the inode hash table and caused
oopses in find_inode_fast().

Disable stale HFI first thing in intel_init_thermal(), which runs at CPU
identify time: from start_kernel() for the boot CPU (SYSTEM_BOOTING) and
from smp_init() for APs (SYSTEM_SCHEDULING). This also covers kernels
built with CONFIG_INTEL_HFI_THERMAL=n. Since intel_init_thermal() also
runs on post-boot CPU hotplug and resume, skip the check once
system_state >= SYSTEM_RUNNING when CONFIG_INTEL_HFI_THERMAL is enabled
so an incoming CPU does not disable an active HFI instance.

A package with no CPU online at boot (e.g. with maxcpus= or nr_cpus=)
keeps writing to the previous kernel's table until one of its CPUs comes
online later. Keep a check in intel_hfi_online() to catch such a package
when it first comes online; with the earlier check in
intel_init_thermal(), that is the only case where intel_hfi_online() can
find HFI enabled. Log a warning mentioning potential memory corruption in
both paths, since writes may already have occurred. Only the previous
kernel's syscore shutdown callback (commit 437ce3015e51 ("thermal: intel:
hfi: Disable HFI on shutdown and kexec")) protects the window before a
CPU in the package comes online; this covers previous kernels that do
not.

If a thermal netlink client subscribes later, HFI is re-enabled with this
kernel's table on processors that honor subsequent writes to
MSR_IA32_HW_FEEDBACK_PTR (some processors ignore writes after the first
one following reset and keep writing to the initial table).

Also update the kernel-doc of intel_hfi_online(), which still described
it as always enabling HFI.

Fixes: b33f3d2677b8 ("thermal: intel: hfi: Enable HFI only when required")
Cc: stable@vger.kernel.org
Suggested-by: Ricardo Neri <ricardo.neri-calderon@linux.intel.com>
Signed-off-by: Jez Ng <jez@sfcompute.com>
---
Changes in v2:
- Rebase onto linux-pm/linux-next (7161004595a7) and drop patch 1 (applied
  as commit 437ce3015e51).
- Disable stale HFI early in intel_init_thermal() (guarded by
  system_state >= SYSTEM_RUNNING when CONFIG_INTEL_HFI_THERMAL=y), keeping
  the intel_hfi_online() check only for packages with no CPU online at
  boot (e.g. maxcpus=/nr_cpus=).
- Change pr_info() to pr_warn() mentioning potential memory corruption.
- Qualify the re-enable sentence in the changelog for CPUs that ignore
  subsequent writes to MSR_IA32_HW_FEEDBACK_PTR.
- Retested on dual-socket Sapphire Rapids (Xeon Platinum 8462Y+, family 6
  model 143 stepping 8, microcode 0x2b000650):
  - Normal kexec from unpatched 7.0: stale HFI disabled on CPU 0 at 6.29s
    and CPU 32 during smp_init() before 6.44s (ahead of ACPI init at
    9.50s); post-boot CPU 1 offline/online left active HFI enabled.
  - Kexec with maxcpus=1: CPU 0 disabled package 0 in intel_init_thermal();
    post-boot online of CPU 32 hit the intel_hfi_online() fallback for
    package 1.
  - Verified on the same host that subsequent MSR_IA32_HW_FEEDBACK_PTR
    writes are honored across two distinct mlocked pages (after clearing
    HFI_UPDATED, hardware wrote fresh tables to each new address and left
    prior pages untouched).
- Link to v1: https://patch.msgid.link/20261028-hfi-kexec-v1-0-956234dcfb2b@sfcompute.com

The v2 edits, testing, and changelog updates were done via Claude Code
(Gemini 4 Neon), and I reviewed all of it.
---
 drivers/thermal/intel/intel_hfi.c   | 26 +++++++++++++++++++-------
 drivers/thermal/intel/intel_hfi.h   |  4 ++++
 drivers/thermal/intel/therm_throt.c | 27 +++++++++++++++++++++++++++
 3 files changed, 50 insertions(+), 7 deletions(-)

diff --git a/drivers/thermal/intel/intel_hfi.c b/drivers/thermal/intel/intel_hfi.c
index ddecb2901ac3..651abd8b8797 100644
--- a/drivers/thermal/intel/intel_hfi.c
+++ b/drivers/thermal/intel/intel_hfi.c
@@ -51,7 +51,6 @@
 
 /* Hardware Feedback Interface MSR configuration bits */
 #define HW_FEEDBACK_PTR_VALID_BIT		BIT(0)
-#define HW_FEEDBACK_CONFIG_HFI_ENABLE_BIT	BIT(0)
 
 /* CPUID detection and enumeration definitions for HFI */
 
@@ -418,13 +417,15 @@ static bool hfi_disable_if_enabled(void)
 }
 
 /**
- * intel_hfi_online() - Enable HFI on @cpu
- * @cpu:	CPU in which the HFI will be enabled
+ * intel_hfi_online() - Set up HFI on @cpu
+ * @cpu:	CPU that is coming online
  *
- * Enable the HFI to be used in @cpu. The HFI is enabled at the package
- * level. The first CPU in the package to come online does the full HFI
- * initialization. Subsequent CPUs will just link themselves to the HFI
- * instance of their package.
+ * The HFI is enabled at the package level. The first CPU in the package to
+ * come online does the full HFI initialization, including disabling HFI if a
+ * previous kernel left it enabled and no CPU in the package was online at
+ * boot. HFI is enabled only when there are thermal netlink clients.
+ * Subsequent CPUs will just link themselves to the HFI instance of their
+ * package.
  *
  * This function is called before enabling the thermal vector in the local APIC
  * in order to ensure that @cpu has an associated HFI instance when it receives
@@ -467,6 +468,17 @@ void intel_hfi_online(unsigned int cpu)
 	if (hfi_instance->hdr)
 		goto enable;
 
+	/*
+	 * A previous kernel may have left HFI enabled across kexec.
+	 * intel_init_thermal() disables it on CPUs online at boot, so this
+	 * only catches a package that had no CPU online during boot (e.g.
+	 * with maxcpus= or nr_cpus=). Only the previous kernel's syscore
+	 * shutdown callback protects the time before that.
+	 */
+	if (hfi_disable_if_enabled())
+		pr_warn("HFI was enabled on package %u by a previous kernel; disabled it. Memory may be corrupted.\n",
+			pkg_id);
+
 	/*
 	 * Hardware is programmed with the physical address of the first page
 	 * frame of the table. Hence, the allocated memory must be page-aligned.
diff --git a/drivers/thermal/intel/intel_hfi.h b/drivers/thermal/intel/intel_hfi.h
index 325aa78b745c..6dfeec35e2d3 100644
--- a/drivers/thermal/intel/intel_hfi.h
+++ b/drivers/thermal/intel/intel_hfi.h
@@ -2,6 +2,10 @@
 #ifndef _INTEL_HFI_H
 #define _INTEL_HFI_H
 
+#include <linux/bits.h>
+
+#define HW_FEEDBACK_CONFIG_HFI_ENABLE_BIT	BIT(0)
+
 #if defined(CONFIG_INTEL_HFI_THERMAL)
 void __init intel_hfi_init(void);
 void intel_hfi_online(unsigned int cpu);
diff --git a/drivers/thermal/intel/therm_throt.c b/drivers/thermal/intel/therm_throt.c
index 1688f6362f6f..6327b05e5d75 100644
--- a/drivers/thermal/intel/therm_throt.c
+++ b/drivers/thermal/intel/therm_throt.c
@@ -1382,12 +1382,39 @@ void __init therm_lvt_init(void)
 		lvtthmr_init = apic_read(APIC_LVTTHMR);
 }
 
+static void intel_hfi_disable_stale(struct cpuinfo_x86 *c)
+{
+	u64 msr_val;
+
+	if (!cpu_has(c, X86_FEATURE_HFI))
+		return;
+
+	/*
+	 * intel_init_thermal() also runs on post-boot CPU hotplug and resume.
+	 * Before SYSTEM_RUNNING (BSP in SYSTEM_BOOTING, APs in
+	 * SYSTEM_SCHEDULING), no netlink client can have enabled HFI.
+	 */
+	if (IS_ENABLED(CONFIG_INTEL_HFI_THERMAL) && system_state >= SYSTEM_RUNNING)
+		return;
+
+	rdmsrq(MSR_IA32_HW_FEEDBACK_CONFIG, msr_val);
+	if (!(msr_val & HW_FEEDBACK_CONFIG_HFI_ENABLE_BIT))
+		return;
+
+	wrmsrq(MSR_IA32_HW_FEEDBACK_CONFIG,
+	       msr_val & ~HW_FEEDBACK_CONFIG_HFI_ENABLE_BIT);
+	pr_warn("CPU%d: HFI was enabled by a previous kernel; disabled it. Memory may be corrupted.\n",
+		smp_processor_id());
+}
+
 void intel_init_thermal(struct cpuinfo_x86 *c)
 {
 	unsigned int cpu = smp_processor_id();
 	struct msr val;
 	int tm2 = 0;
 
+	intel_hfi_disable_stale(c);
+
 	if (!intel_thermal_supported(c))
 		return;
 

---
base-commit: 7161004595a766697526af856704f9cebad77ff6
change-id: 20261027-hfi-kexec-e7c4b7f584be

Best regards,
--  
Jez Ng <jez@sfcompute.com>

