From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Wed, 23 Dec 2026 11:55:39 -0800
Subject: [PATCH 7/8] ARM: tegra: pass the LP0 warm boot code to Linux
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-tegra-lp0-v1-7-635d7889fcad@proton.me>
References: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
In-Reply-To: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5345;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=gFuhZB/15Y4KNlhDQ5LzK8JdZO9CnvaZLaZamj1OnZU=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66uUhXzXKxJjuf9JaybWJ62fNv3u3JW0OHdP72fXt4
 WkBk1mPOkpZGMS4GGTFFFlYGwxT559gCyjUn3cIZg4rE8gQBi5OAZjIs02MDPfD883SuIovLRKZ
 ul/nRGSsVMfPhX2Hv1Ukvn9T9szkWjDDfwe19MkdS34V39xn1yW4flu3Y4D59ztGm/6fkrj9ujz
 nHjcA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Linux enters LP0 only if the PMC node has "nvidia,lp0-vec", the address
and size of the warm boot code, and falls back to LP1 otherwise. When
TEGRA_LP0 is enabled and the warm boot code was prepared, add the
property to the PMC node of the running SoC, and reserve its memory so
that Linux leaves it alone.

The Tegra20 and Tegra30 warm boot code record the address and size of
the prepared code for this. On Tegra20 the kernel gets the property in
addition to the lp0_vec= argument on its command line.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 arch/arm/include/asm/arch-tegra/warmboot.h |  5 +++
 arch/arm/mach-tegra/dt-setup.c             | 68 ++++++++++++++++++++++++++++++
 arch/arm/mach-tegra/tegra20/warmboot.c     |  5 +++
 arch/arm/mach-tegra/tegra30/warmboot.c     | 16 ++++---
 4 files changed, 88 insertions(+), 6 deletions(-)

diff --git a/arch/arm/include/asm/arch-tegra/warmboot.h b/arch/arm/include/asm/arch-tegra/warmboot.h
index 4352f1dc5..fc90af85c 100644
--- a/arch/arm/include/asm/arch-tegra/warmboot.h
+++ b/arch/arm/include/asm/arch-tegra/warmboot.h
@@ -119,6 +119,11 @@ union scratch3_reg {
 int warmboot_save_sdram_params(void);
 
 int warmboot_prepare_code(u32 seg_address, u32 seg_length);
+
+/* set by warmboot_prepare_code() on success, for the kernel DT */
+extern u32 warmboot_code_addr;
+extern u32 warmboot_code_size;
+
 void wb_start(void);	/* Start of WB assembly code */
 void wb_end(void);	/* End of WB assembly code */
 
diff --git a/arch/arm/mach-tegra/dt-setup.c b/arch/arm/mach-tegra/dt-setup.c
index 5ec8e386c..b17734fc4 100644
--- a/arch/arm/mach-tegra/dt-setup.c
+++ b/arch/arm/mach-tegra/dt-setup.c
@@ -7,10 +7,75 @@
 #include <fdtdec.h>
 #include <fdt_simplefb.h>
 #include <fdt_support.h>
+#include <log.h>
 #include <stdlib.h>
 #include <linux/if_ether.h>
+#include <asm/arch-tegra/ap.h>
 #include <asm/arch-tegra/cboot.h>
+#include <asm/arch-tegra/gp_padctrl.h>
 #include <asm/arch-tegra/gpu.h>
+#include <asm/arch-tegra/warmboot.h>
+
+/*
+ * Tell Linux where the LP0 warm boot code is ("nvidia,lp0-vec" in the PMC
+ * node) and keep that memory away from it. Nothing is added if the code
+ * could not be prepared, so the kernel cannot select LP0 then.
+ */
+u32 warmboot_code_addr;
+u32 warmboot_code_size;
+
+static void ft_lp0_vec_setup(void *blob)
+{
+	const char *compatible;
+	fdt32_t vec[2];
+	int node, ret;
+
+	if (!warmboot_code_addr)
+		return;
+
+	switch (tegra_get_chip()) {
+	case CHIPID_TEGRA20:
+		compatible = "nvidia,tegra20-pmc";
+		break;
+
+	case CHIPID_TEGRA30:
+		compatible = "nvidia,tegra30-pmc";
+		break;
+
+	case CHIPID_TEGRA114:
+		compatible = "nvidia,tegra114-pmc";
+		break;
+
+	case CHIPID_TEGRA124:
+		compatible = "nvidia,tegra124-pmc";
+		break;
+
+	case CHIPID_TEGRA210:
+		compatible = "nvidia,tegra210-pmc";
+		break;
+
+	default:
+		return;
+	}
+
+	node = fdt_node_offset_by_compatible(blob, -1, compatible);
+	if (node < 0) {
+		log_warning("LP0: no PMC node in the kernel DT\n");
+		return;
+	}
+
+	ret = fdt_add_mem_rsv(blob, warmboot_code_addr, warmboot_code_size);
+	if (ret) {
+		log_err("LP0: cannot reserve the warm boot code: %s\n", fdt_strerror(ret));
+		return;
+	}
+
+	vec[0] = cpu_to_fdt32(warmboot_code_addr);
+	vec[1] = cpu_to_fdt32(warmboot_code_size);
+	ret = fdt_setprop(blob, node, "nvidia,lp0-vec", vec, sizeof(vec));
+	if (ret)
+		log_err("LP0: cannot set nvidia,lp0-vec: %s\n", fdt_strerror(ret));
+}
 
 /*
  * This function is called right before the kernel is booted. "blob" is the
@@ -44,6 +109,9 @@ int ft_system_setup(void *blob, struct bd_info *bd)
 		fdt_simplefb_enable_and_mem_rsv(blob);
 	}
 
+	if (IS_ENABLED(CONFIG_TEGRA_LP0))
+		ft_lp0_vec_setup(blob);
+
 	return 0;
 }
 
diff --git a/arch/arm/mach-tegra/tegra20/warmboot.c b/arch/arm/mach-tegra/tegra20/warmboot.c
index 4e50c2ece..1a235f566 100644
--- a/arch/arm/mach-tegra/tegra20/warmboot.c
+++ b/arch/arm/mach-tegra/tegra20/warmboot.c
@@ -604,6 +604,11 @@ int warmboot_prepare_code(u32 seg_address, u32 seg_length)
 	if (is_signed)
 		err = sign_wb_code(seg_address, dst_header->length_insecure);
 
+	if (!err) {
+		warmboot_code_addr = seg_address;
+		warmboot_code_size = seg_length;
+	}
+
 fail:
 	if (err)
 		printf("Warning: warmboot code copy failed (error=%d)\n", err);
diff --git a/arch/arm/mach-tegra/tegra30/warmboot.c b/arch/arm/mach-tegra/tegra30/warmboot.c
index 99087cb1f..f40e66993 100644
--- a/arch/arm/mach-tegra/tegra30/warmboot.c
+++ b/arch/arm/mach-tegra/tegra30/warmboot.c
@@ -759,12 +759,16 @@ int warmboot_prepare_code(u32 seg_address, u32 seg_length)
 		err = sign_wb_code(seg_address, dst_header->length_insecure);
 
 fail:
-	if (err)
+	if (err) {
 		log_warning("LP0: cannot prepare the warm boot code: %d\n", err);
-	else
-		log_info("LP0: warm boot code at 0x%08x, %s\n", seg_address,
-			 is_encrypted ? "encrypted and signed" :
-			 is_signed ? "signed" : "plain");
+		return err;
+	}
 
-	return err;
+	warmboot_code_addr = seg_address;
+	warmboot_code_size = seg_length;
+	log_info("LP0: warm boot code at 0x%08x, %s\n", seg_address,
+		 is_encrypted ? "encrypted and signed" :
+		 is_signed ? "signed" : "plain");
+
+	return 0;
 }

-- 
2.53.0

