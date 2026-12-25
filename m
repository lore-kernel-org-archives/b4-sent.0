From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:33 +0100
Subject: [PATCH RFC 2/6] rockchip: Reset to BootROM download mode on hang
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-2-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5294; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=3Ar63Jak/L87RR4JQrJ035tfi5GtSZc/DHBuDs+1uOI=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvsyhSfwknjY1DO2mVfwGcfkB2nNVuiR+mGfh
 fcSBa+v3JyJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MgAKCRA7Xj/jnsft
 6VKtCACw6D8pQaQcEcT4d93KJPHNSicH/ISdx8Bd0tD8idj/A+8BjulwNIWLEYmmOED0r1WagcK
 Un/QChup/w8jAR2/WIHdKTgSJXT2ETasHIgr0y4U+YA/yR36oLTSjo755PjZHCa8WRlKE8lwA9V
 B3uTcHAqTYvRG/VseMNVgU0QASu3YLOEaDPpUlpA3dLZq0HziUFK2jFnXa1B6CPhn/ilKeZkJf+
 VRhhsb+7xQpjQn6Q+lf4WK3mvHekW9NSISGs590aQwYRKYF/+jWFOLBafs8z36HN1/LDH0qi5HX
 dBPreAx5zXzbbnkJ9ak8EsuFHsqtvA1Z32W4gkcCNymHg8Hi
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jonas Karlman <jonas@kwiboo.se>

Add support to reset to BootROM download mode on hang in U-Boot SPL and
proper. ROCKCHIP_HANG_TO_BROM can be used to enable this feature.

Example when SPL cannot load FIT:

  U-Boot SPL 2024.04-rc1 (Feb 01 2024 - 23:01:12 +0000)
  Trying to boot from MMC1
  mmc_load_image_raw_sector: mmc block read error
  Trying to boot from MMC2
  Card did not respond to voltage select! : -110
  spl: mmc init failed with error: -95
  Trying to boot from MMC1
  mmc_load_image_raw_sector: mmc block read error
  SPL: failed to boot from all boot devices
  ### ERROR ### Please RESET the board ###
  entering download mode ...
  resetting ...

Procedure to start BootROM download mode:
- U-Boot SPL or proper write 0xEF08A53C to BOOT_MODE_REG and then reset
- BootROM loads and run boot code (TPL) from e.g. SPI > eMMC > SD-card
- TPL check for 0xEF08A53C in BOOT_MODE_REG very early, i.e. Rockchip
  TPL blobs check for this value directly at start
- TPL return to BootROM with a return value != 0
- BootROM enter download mode

Signed-off-by: Jonas Karlman <jonas@kwiboo.se>
Link: https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se
[rpardini: rebased, SOC_CON1 part split out, default n and no generic
 defconfig changes, add Kconfig help]
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm/mach-rockchip/Kconfig     | 21 +++++++++++++++++++++
 arch/arm/mach-rockchip/Makefile    |  7 +++----
 arch/arm/mach-rockchip/boot_mode.c | 25 ++++++++++++++++++++-----
 3 files changed, 44 insertions(+), 9 deletions(-)

diff --git a/arch/arm/mach-rockchip/Kconfig b/arch/arm/mach-rockchip/Kconfig
index c1dbcce1e27..5d22af3b3fe 100644
--- a/arch/arm/mach-rockchip/Kconfig
+++ b/arch/arm/mach-rockchip/Kconfig
@@ -740,6 +740,27 @@ config TPL_ROCKCHIP_EARLYRETURN_TO_BROM
 	  This enables support code in the BOOT0 hook for the TPL stage
 	  to allow multiple entries.
 
+config ROCKCHIP_HANG_TO_BROM
+	bool "Reset to BootROM download mode on hang"
+	select SHOW_BOOT_PROGRESS
+	help
+	  Write BOOT_BROM_DOWNLOAD to the boot mode register and reset when
+	  U-Boot proper reports BOOTSTAGE_ID_NEED_RESET, e.g. on hang(). The
+	  first boot stage then returns to the BootROM, which enters download
+	  (MaskROM) mode, so the board can be recovered over USB.
+
+	  This gives low-level access to the board over USB after any
+	  failure, so only enable it where that is acceptable.
+
+config SPL_ROCKCHIP_HANG_TO_BROM
+	bool "Reset to BootROM download mode on hang in SPL"
+	default y if ROCKCHIP_HANG_TO_BROM
+	select SPL_SHOW_BOOT_PROGRESS
+	help
+	  Same as ROCKCHIP_HANG_TO_BROM, for U-Boot SPL: reset to BootROM
+	  download (MaskROM) mode when SPL hangs, e.g. when it cannot load
+	  the next stage from any boot device.
+
 config SPL_MMC
 	default y if !SPL_ROCKCHIP_BACK_TO_BROM
 
diff --git a/arch/arm/mach-rockchip/Makefile b/arch/arm/mach-rockchip/Makefile
index d3bc0689f89..44a2f3cd531 100644
--- a/arch/arm/mach-rockchip/Makefile
+++ b/arch/arm/mach-rockchip/Makefile
@@ -16,16 +16,15 @@ obj-tpl-$(CONFIG_ROCKCHIP_PX30) += px30-board-tpl.o spl_common.o
 obj-spl-$(CONFIG_ROCKCHIP_RK3036) += rk3036-board-spl.o spl_common.o
 
 ifeq ($(CONFIG_XPL_BUILD)$(CONFIG_TPL_BUILD),)
+obj-$(CONFIG_ROCKCHIP_COMMON_BOARD) += board.o
+endif
 
+ifeq ($(CONFIG_TPL_BUILD),)
 # Always include boot_mode.o, as we bypass it (i.e. turn it off)
 # inside of boot_mode.c when CONFIG_ROCKCHIP_BOOT_MODE_REG is 0.  This way,
 # we can have the preprocessor correctly recognise both 0x0 and 0
 # meaning "turn it off".
 obj-y += boot_mode.o
-obj-$(CONFIG_ROCKCHIP_COMMON_BOARD) += board.o
-endif
-
-ifeq ($(CONFIG_TPL_BUILD),)
 obj-$(CONFIG_DISPLAY_CPUINFO) += cpu-info.o
 endif
 
diff --git a/arch/arm/mach-rockchip/boot_mode.c b/arch/arm/mach-rockchip/boot_mode.c
index 6feda78ce5d..35ee33b3cd8 100644
--- a/arch/arm/mach-rockchip/boot_mode.c
+++ b/arch/arm/mach-rockchip/boot_mode.c
@@ -4,6 +4,7 @@
  */
 
 #include <adc.h>
+#include <bootstage.h>
 #include <command.h>
 #include <env.h>
 #include <log.h>
@@ -26,12 +27,19 @@ __weak void rockchip_boot_mode_prepare_dnl_reset(void)
 {
 }
 
-void set_back_to_bootrom_dnl_flag(void)
+static void set_back_to_bootrom_dnl_flag(void)
 {
 	rockchip_boot_mode_prepare_dnl_reset();
 	writel(BOOT_BROM_DOWNLOAD, CONFIG_ROCKCHIP_BOOT_MODE_REG);
 }
 
+static void rockchip_reset_to_dnl_mode(void)
+{
+	puts("entering download mode ...\n");
+	set_back_to_bootrom_dnl_flag();
+	do_reset(NULL, 0, 0, NULL);
+}
+
 /*
  * detect download key status by adc, most rockchip
  * based boards use adc sample the download key status,
@@ -79,12 +87,19 @@ __weak int rockchip_dnl_key_pressed(void)
 #endif
 }
 
-void rockchip_dnl_mode_check(void)
+#if CONFIG_IS_ENABLED(ROCKCHIP_HANG_TO_BROM)
+void show_boot_progress(int val)
+{
+	if (val == -BOOTSTAGE_ID_NEED_RESET)
+		rockchip_reset_to_dnl_mode();
+}
+#endif
+
+static void rockchip_dnl_mode_check(void)
 {
 	if (rockchip_dnl_key_pressed()) {
-		printf("download key pressed, entering download mode...");
-		set_back_to_bootrom_dnl_flag();
-		do_reset(NULL, 0, 0, NULL);
+		puts("download key pressed, ");
+		rockchip_reset_to_dnl_mode();
 	}
 }
 

-- 
2.56.1

