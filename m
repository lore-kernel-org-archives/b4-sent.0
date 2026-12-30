From: Igor Velkov <iav@iav.lv>
Date: Wed, 30 Dec 2026 03:12:06 +0000
Subject: [PATCH 1/2] arm: mvebu: helios4: switch to standard boot
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-helios4-bootstd-v1-1-1236ecbaa98c@iav.lv>
References: <20261230-helios4-bootstd-v1-0-1236ecbaa98c@iav.lv>
In-Reply-To: <20261230-helios4-bootstd-v1-0-1236ecbaa98c@iav.lv>
To: u-boot@lists.u-boot-project.org
Cc: Dennis Gilmore <dgilmore@redhat.com>, Tom Rini <trini@konsulko.com>, 
 Stefan Roese <stefan.roese@mailbox.org>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=4304; i=iav@iav.lv;
 h=from:subject:message-id; bh=Ocbtf4LyaiOXVeXumb0sis49UgL+zANPi8VInxE2LIE=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkmZZ1t9pwnVhgs8f+99U3GCV3uUrM3TNbiH//rW7bna
 TPtFuztKGVhEONikBVTZJlwSONWxpKrf/09zB/AzGFlAhnCwMUpABOp0WFkeH5q3cL0uduf/K1l
 4NPpnxh0UMdo7cJbS3zOevB4/69OfcPwT80qWOrHyzUtxcs/PbRb0/MiPPVPjO0yhT23DeLv6Vq
 G8QAA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the deprecated distro boot scripts with standard boot.

By default standard boot tries SATA before USB. Keep the present device
order, SD card, USB, SATA, network, and the name of the network boot
script in a text environment file. USB and SATA now cover all disks, not
only the first one. The EFI boot manager now runs before all of them.

Keep the sysboot command: the distro boot scripts in a saved environment
need it.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 board/kobol/helios4/helios4.env |  4 +++
 configs/helios4_defconfig       |  3 +-
 include/configs/helios4.h       | 61 +----------------------------------------
 3 files changed, 7 insertions(+), 61 deletions(-)

diff --git a/board/kobol/helios4/helios4.env b/board/kobol/helios4/helios4.env
new file mode 100644
index 00000000000..2fbc0e8e3f6
--- /dev/null
+++ b/board/kobol/helios4/helios4.env
@@ -0,0 +1,4 @@
+/* SPDX-License-Identifier: GPL-2.0+ */
+
+boot_targets=mmc usb scsi pxe dhcp
+boot_script_dhcp=boot.scr.uimg
diff --git a/configs/helios4_defconfig b/configs/helios4_defconfig
index 328e9e92727..9df0898f7fb 100644
--- a/configs/helios4_defconfig
+++ b/configs/helios4_defconfig
@@ -27,7 +27,7 @@ CONFIG_DEBUG_UART_BASE=0xf1012000
 CONFIG_DEBUG_UART_CLOCK=250000000
 CONFIG_PCI=y
 CONFIG_DEBUG_UART=y
-CONFIG_DISTRO_DEFAULTS=y
+CONFIG_BOOTSTD_FULL=y
 CONFIG_BOOTDELAY=3
 CONFIG_USE_PREBOOT=y
 CONFIG_SYS_CONSOLE_INFO_QUIET=y
@@ -49,6 +49,7 @@ CONFIG_CMD_USB=y
 CONFIG_CMD_TFTPPUT=y
 CONFIG_CMD_CACHE=y
 CONFIG_CMD_TIME=y
+CONFIG_CMD_SYSBOOT=y
 CONFIG_ENV_OVERWRITE=y
 CONFIG_ENV_MIN_ENTRIES=128
 CONFIG_ARP_TIMEOUT=200
diff --git a/include/configs/helios4.h b/include/configs/helios4.h
index a3b6335a541..44af1976a8e 100644
--- a/include/configs/helios4.h
+++ b/include/configs/helios4.h
@@ -37,62 +37,6 @@
  */
 #include "mv-common.h"
 
-/* Include the common distro boot environment */
-#ifdef CONFIG_MMC
-#define BOOT_TARGET_DEVICES_MMC(func) func(MMC, mmc, 0)
-#else
-#define BOOT_TARGET_DEVICES_MMC(func)
-#endif
-
-#ifdef CONFIG_USB_STORAGE
-#define BOOT_TARGET_DEVICES_USB(func) func(USB, usb, 0)
-#else
-#define BOOT_TARGET_DEVICES_USB(func)
-#endif
-
-#ifndef CONFIG_SCSI
-#define BOOT_TARGET_DEVICES_SCSI_BUS0(func)
-#define BOOT_TARGET_DEVICES_SCSI_BUS1(func)
-#define BOOT_TARGET_DEVICES_SCSI_BUS2(func)
-#else
-/*
- * With SCSI enabled, M.2 SATA is always located on bus 0
- */
-#define BOOT_TARGET_DEVICES_SCSI_BUS0(func) func(SCSI, scsi, 0)
-
-/*
- * Either one or both mPCIe slots may be configured as mSATA interfaces. The
- * SCSI bus ids are assigned based on sequence of hardware present, not always
- * tied to hardware slot ids. As such, use second SCSI bus if either slot is
- * set for SATA, and only use third SCSI bus if both slots are SATA enabled.
- */
-#if defined (CONFIG_HELIOS4_CON2_SATA) || defined (CONFIG_HELIOS4_CON3_SATA)
-#define BOOT_TARGET_DEVICES_SCSI_BUS1(func) func(SCSI, scsi, 1)
-#else
-#define BOOT_TARGET_DEVICES_SCSI_BUS1(func)
-#endif
-
-#if defined (CONFIG_HELIOS4_CON2_SATA) && defined (CONFIG_HELIOS4_CON3_SATA)
-#define BOOT_TARGET_DEVICES_SCSI_BUS2(func) func(SCSI, scsi, 2)
-#else
-#define BOOT_TARGET_DEVICES_SCSI_BUS2(func)
-#endif
-
-#endif /* CONFIG_SCSI */
-
-/*
- * The SCSI buses are attempted in increasing bus order, there is no current
- * mechanism to alter the default bus priority order for booting.
- */
-#define BOOT_TARGET_DEVICES(func) \
-	BOOT_TARGET_DEVICES_MMC(func) \
-	BOOT_TARGET_DEVICES_USB(func) \
-	BOOT_TARGET_DEVICES_SCSI_BUS0(func) \
-	BOOT_TARGET_DEVICES_SCSI_BUS1(func) \
-	BOOT_TARGET_DEVICES_SCSI_BUS2(func) \
-	func(PXE, pxe, na) \
-	func(DHCP, dhcp, na)
-
 #define KERNEL_ADDR_R	__stringify(0x800000)
 #define FDT_ADDR_R	__stringify(0x100000)
 #define RAMDISK_ADDR_R	__stringify(0x1800000)
@@ -106,13 +50,10 @@
 	"scriptaddr=" SCRIPT_ADDR_R "\0" \
 	"pxefile_addr_r=" PXEFILE_ADDR_R "\0"
 
-#include <config_distro_bootcmd.h>
-
 #define CFG_EXTRA_ENV_SETTINGS \
 	RELOCATION_LIMITS_ENV_SETTINGS \
 	LOAD_ADDRESS_ENV_SETTINGS \
 	"fdtfile=" CONFIG_DEFAULT_DEVICE_TREE ".dtb\0" \
-	"console=ttyS0,115200\0" \
-	BOOTENV
+	"console=ttyS0,115200\0"
 
 #endif /* _CONFIG_HELIOS4_H */

-- 
2.53.0

