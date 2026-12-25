From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:32 +0100
Subject: [PATCH RFC 1/6] rockchip: Keep boot mode register across the
 download mode reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-1-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4814; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=zEHdObE4zA54zQYq5avcLMh7LqemM3WTzpQPSMrx6k0=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvsxionGgdu7tQBzSL4Jy3OywJNsNdwVY/IHu
 MABlV3CZEyJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MQAKCRA7Xj/jnsft
 6QtvB/9LfiZ4/EU3zndYtTE8VDDZe3wHr8qHZS0A3k/lnB3ucoulFTfC2wBPW2ScKZ1oWl0Q2u+
 BncoFxmLDubsTK+uWf8IHQs9YyfL1V51+YvS8GejO6g1srPjmfacM2X1IQw6Mi87jWIJoZQDzYc
 /Q0lykxwER0+1sMwYFIEr/G6xzjGukbefR7/nEwBduLw8tqQVrtlAKbbIv39mg4Ly8koWOMTQII
 dMdIkY/5F/bS80ph+FU5yqXVJnfghhYbLktO0HtZLkLG1zMYtmjRmr+jLSZM0AgaejfxPcdWDVu
 fPbUSR3abhi9m3mMcHs3lOP0YlFgWZaFvw4RnM8eEXTyV33P
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Jonas Karlman <jonas@kwiboo.se>

To enter BootROM download (MaskROM) mode, U-Boot writes
BOOT_BROM_DOWNLOAD to BOOT_MODE_REG and resets; the first boot stage
(e.g. a Rockchip DDR init blob) checks for this value very early and
returns to the BootROM, which then enters download mode.

On RK3568 and RK3588 BOOT_MODE_REG is reset to 0 when the board is
reset after TF-A has been loaded, so the flag is lost and the board
just boots again. To fix this the SOC_CON1 reg value is reset prior to
issuing a global reset.

Add a weak rockchip_boot_mode_prepare_dnl_reset() hook, called right
before the flag is written, and implement it for RK3568 and RK3588.

Signed-off-by: Jonas Karlman <jonas@kwiboo.se>
Link: https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se
[rpardini: split the SOC_CON1 part out of the RFC, move it to a per-SoC
 hook with named registers]
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm/include/asm/arch-rockchip/boot_mode.h |  7 +++++++
 arch/arm/mach-rockchip/boot_mode.c             |  5 +++++
 arch/arm/mach-rockchip/rk3568/rk3568.c         | 13 +++++++++++++
 arch/arm/mach-rockchip/rk3588/rk3588.c         | 15 +++++++++++++++
 4 files changed, 40 insertions(+)

diff --git a/arch/arm/include/asm/arch-rockchip/boot_mode.h b/arch/arm/include/asm/arch-rockchip/boot_mode.h
index 6b2a610cf4c..e9b7c760e22 100644
--- a/arch/arm/include/asm/arch-rockchip/boot_mode.h
+++ b/arch/arm/include/asm/arch-rockchip/boot_mode.h
@@ -20,6 +20,13 @@
 
 #ifndef __ASSEMBLY__
 int setup_boot_mode(void);
+
+/*
+ * SoC hook called right before BOOT_BROM_DOWNLOAD is written to the boot
+ * mode register, to make sure the register keeps its value across the
+ * reset that follows.
+ */
+void rockchip_boot_mode_prepare_dnl_reset(void);
 #endif
 
 #endif
diff --git a/arch/arm/mach-rockchip/boot_mode.c b/arch/arm/mach-rockchip/boot_mode.c
index 55e9456668a..6feda78ce5d 100644
--- a/arch/arm/mach-rockchip/boot_mode.c
+++ b/arch/arm/mach-rockchip/boot_mode.c
@@ -22,8 +22,13 @@ int setup_boot_mode(void)
 
 #else
 
+__weak void rockchip_boot_mode_prepare_dnl_reset(void)
+{
+}
+
 void set_back_to_bootrom_dnl_flag(void)
 {
+	rockchip_boot_mode_prepare_dnl_reset();
 	writel(BOOT_BROM_DOWNLOAD, CONFIG_ROCKCHIP_BOOT_MODE_REG);
 }
 
diff --git a/arch/arm/mach-rockchip/rk3568/rk3568.c b/arch/arm/mach-rockchip/rk3568/rk3568.c
index 2b1eafee37c..cc593ac3224 100644
--- a/arch/arm/mach-rockchip/rk3568/rk3568.c
+++ b/arch/arm/mach-rockchip/rk3568/rk3568.c
@@ -8,12 +8,14 @@
 #include <dm.h>
 #include <misc.h>
 #include <asm/armv8/mmu.h>
+#include <asm/arch-rockchip/boot_mode.h>
 #include <asm/arch-rockchip/bootrom.h>
 #include <asm/arch-rockchip/grf_rk3568.h>
 #include <asm/arch-rockchip/hardware.h>
 #include <dt-bindings/clock/rk3568-cru.h>
 
 #define PMUGRF_BASE			0xfdc20000
+#define PMUGRF_SOC_CON1			0x0104
 #define GRF_BASE			0xfdc60000
 #define GRF_GPIO1B_DS_2			0x218
 #define GRF_GPIO1B_DS_3			0x21c
@@ -114,6 +116,17 @@ void board_debug_uart_init(void)
 		     GPIO0D0_UART2_RXM0 << GPIO0D0_SHIFT);
 }
 
+/*
+ * TF-A sets PMUGRF_SOC_CON1, which makes the global reset also clear the
+ * boot mode register: the BOOT_BROM_DOWNLOAD flag is lost and the board
+ * boots normally instead of entering download (MaskROM) mode. Clear it
+ * before the download mode reset.
+ */
+void rockchip_boot_mode_prepare_dnl_reset(void)
+{
+	writel(0x00040000, PMUGRF_BASE + PMUGRF_SOC_CON1);
+}
+
 int arch_cpu_init(void)
 {
 #ifdef CONFIG_XPL_BUILD
diff --git a/arch/arm/mach-rockchip/rk3588/rk3588.c b/arch/arm/mach-rockchip/rk3588/rk3588.c
index f69792670d0..4a23121bd88 100644
--- a/arch/arm/mach-rockchip/rk3588/rk3588.c
+++ b/arch/arm/mach-rockchip/rk3588/rk3588.c
@@ -11,11 +11,15 @@
 #include <misc.h>
 #include <spl.h>
 #include <asm/armv8/mmu.h>
+#include <asm/arch-rockchip/boot_mode.h>
 #include <asm/arch-rockchip/bootrom.h>
 #include <asm/arch-rockchip/grf_rk3588.h>
 #include <asm/arch-rockchip/hardware.h>
 #include <asm/arch-rockchip/ioc_rk3588.h>
 
+#define PMU1GRF_BASE			0xfd58a000
+#define PMU1GRF_SOC_CON1		0x0004
+
 #define USB_GRF_BASE			0xfd5ac000
 #define USB3OTG0_CON1			0x001c
 #define USB3OTG1_CON1			0x0034
@@ -175,6 +179,17 @@ void rockchip_stimer_init(void)
 #endif
 
 #ifndef CONFIG_TPL_BUILD
+/*
+ * TF-A sets PMU1GRF_SOC_CON1, which makes the global reset also clear the
+ * boot mode register: the BOOT_BROM_DOWNLOAD flag is lost and the board
+ * boots normally instead of entering download (MaskROM) mode. Clear it
+ * before the download mode reset.
+ */
+void rockchip_boot_mode_prepare_dnl_reset(void)
+{
+	writel(0xffff0000, PMU1GRF_BASE + PMU1GRF_SOC_CON1);
+}
+
 int arch_cpu_init(void)
 {
 #ifdef CONFIG_XPL_BUILD

-- 
2.56.1

