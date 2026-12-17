From: Igor Velkov <iav@iav.lv>
Date: Thu, 17 Dec 2026 00:18:22 +0000
Subject: [PATCH v2] rockchip: rk3399-rock-pi-4: Enable IO-domain driver in
 SPL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-rock-pi-4-spl-iodomain-v2-1-51fa58cd3313@iav.lv>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ7CIBBFr9LM2jFAaWNceQ/TBcJgJ1YgYIim6
 d3FnsDle8l/f4VCmanAuVshU+XCMTRQhw7sbMKdkF1jUEKNUooebxpztA9MjBpLWpCji0/DAf2
 oeuG1G8hYaPuUyfN7b1+nxjOXV8yf/arKn/2nWiVKPDlve20GUqQubOpxqTBt2/YF+TW86L8AA
 AA=
X-Change-ID: 20261103-b4-rock-pi-4-spl-iodomain-f6230f4d5eac
To: Jagan Teki <jagan@amarulasolutions.com>, 
 Quentin Schulz <u-boot@0leil.net>, 
 Christopher Obbard <chris.obbard@oss.qualcomm.com>, 
 Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>
Cc: Jonas Karlman <jonas@kwiboo.se>, Peter Robinson <pbrobinson@gmail.com>, 
 u-boot@lists.u-boot-project.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=7957; i=iav@iav.lv;
 h=from:subject:message-id; bh=2+gwim2InQEPGpx/+WYeu0eVUYwxYO2BSHgtGS+vqZc=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnKWgH9O+IXJjmvM3ojEXbj3zKp45cXZK0ui1/5SixSV
 5zl2BLZjlIWBjEuBlkxRZYJhzRuZSy5+tffw/wBzBxWJpAhDFycAjCRby8YGZ7kvX0pWW+0K7Lg
 kf9+g3k7dT7XfdOrrunhao+RZfp7Q5Phn8aP5P/zn36TMQuRZ2v2s5JL2+Oi6JO/6eHD/K4L7td
 cWQA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the SD card in a UHS-I mode, vcc_sdio (RK808 LDO4) stays at 1.8 V
across a warm reset such as a watchdog reset or a panic: the PMIC is
not reset, and the card supply on ROCK Pi 4 is not switchable. The SD
I/O domain resets to 3.3 V, and SPL fails to load U-Boot from the card:

  mmc_load_image_raw_sector: mmc block read error

Enable the RK8XX regulator and Rockchip IO-domain drivers in SPL, as
commit 210ab4f60df8 ("rockchip: rk3399-nanopi-4: Enable IO-domain driver
in SPL") does for the NanoPi 4 boards. The IO-domain driver sets the SD
I/O domain to match the voltage of vcc_sdio.

That needs vcc_sdio to keep its voltage. In the current DT its minimum
and maximum are both 3.0 V, so regulator_autoset() sets it to 3.0 V
first. Linux commit 149ff2e99d6a ("arm64: dts: rockchip: Enable SD
UHS-I modes on ROCK Pi 4") [1], queued in the Rockchip tree, lowers the
minimum to 1.8 V, and regulator_autoset() then leaves the voltage as
found. Carry the new minimum in the -u-boot.dtsi until a DT sync brings
it.

The same commit adds vqmmc-supply to sdmmc. dwmci_set_ios() sets vqmmc
to the 3.3 V signalling range, 3.0 V on this board, on every call unless
the MMC core has selected 1.8 V signalling, which U-Boot does not do
here. After a warm reset that would put 3.0 V signalling on a card left
in 1.8 V mode. Delete vqmmc-supply in the -u-boot.dtsi, so that it stays
out after the DT sync.

[1] https://lore.kernel.org/r/20261103-rockpi4-sd-uhs-v1-1-fa394d2046e1@iav.lv

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Tested on ROCK Pi 4A booting U-Boot from SD. The kernel was Armbian's
7.4-rc7, which carries Linux commit 149ff2e99d6a and a patch that sets
vcc_sdio back to 3.0 V in mmc_power_off(); the card ran in SDR104.
vcc_sdio and the SD domain (GRF_IO_VSEL) as read at the U-Boot prompt:

  reset                  boots   vcc_sdio   SD domain   read at prompt
  sysrq-b/panic/wdt      7/7     1.8 V      1.8 V       3 of 7
  reboot, cold boot      2/2     3.0 V      3.3 V       2 of 2

Without this change SPL stops at "mmc block read error" after a warm
reset. The board ran this change on Armbian's U-Boot v2026.10; dw_mmc
and the IO-domain driver are the same as here, and the RK8XX regulator
driver differs only by RK818 LDO9 support. Not tested on ROCK Pi 4C and
ROCK 4SE, whose defconfigs and dtsi are changed the same way.

Changes in v2:
- Carry the 1.8 V vcc_sdio minimum of Linux commit 149ff2e99d6a in the
  -u-boot.dtsi instead of deleting regulator-always-on and
  regulator-boot-on from vcc_sdio (Quentin).
- Delete vqmmc-supply from sdmmc, which the same Linux commit adds.
- Link to v1: https://lore.kernel.org/r/20261103-b4-rock-pi-4-spl-iodomain-v1-1-8dfc34a5e2e2@iav.lv
---
 arch/arm/dts/rk3399-rock-pi-4-u-boot.dtsi | 21 +++++++++++++++++++++
 configs/rock-4se-rk3399_defconfig         |  7 +++++++
 configs/rock-pi-4-rk3399_defconfig        |  7 +++++++
 configs/rock-pi-4c-rk3399_defconfig       |  7 +++++++
 4 files changed, 42 insertions(+)

diff --git a/arch/arm/dts/rk3399-rock-pi-4-u-boot.dtsi b/arch/arm/dts/rk3399-rock-pi-4-u-boot.dtsi
index 4861574636e..0e07fd42251 100644
--- a/arch/arm/dts/rk3399-rock-pi-4-u-boot.dtsi
+++ b/arch/arm/dts/rk3399-rock-pi-4-u-boot.dtsi
@@ -14,12 +14,33 @@
 	};
 };
 
+&i2c0_xfer {
+	bootph-pre-ram;
+};
+
+&io_domains {
+	bootph-pre-ram;
+};
+
 &sdhci {
 	cap-mmc-highspeed;
 	mmc-ddr-1_8v;
 	mmc-hs200-1_8v;
 };
 
+&sdmmc {
+	/*
+	 * Linux adds vqmmc-supply; dw_mmc would then set vcc_sdio to 3.0 V
+	 * on a card left in 1.8 V mode by a warm reset.
+	 */
+	/delete-property/ vqmmc-supply;
+};
+
+&vcc_sdio {
+	bootph-pre-ram;
+	regulator-min-microvolt = <1800000>;
+};
+
 &vdd_log {
 	regulator-init-microvolt = <950000>;
 };
diff --git a/configs/rock-4se-rk3399_defconfig b/configs/rock-4se-rk3399_defconfig
index 7f22aede912..dfec68ac4c0 100644
--- a/configs/rock-4se-rk3399_defconfig
+++ b/configs/rock-4se-rk3399_defconfig
@@ -9,6 +9,7 @@ CONFIG_DEFAULT_DEVICE_TREE="rockchip/rk3399-rock-4se"
 CONFIG_DM_RESET=y
 CONFIG_ROCKCHIP_RK3399=y
 CONFIG_ROCKCHIP_SPI_IMAGE=y
+CONFIG_SPL_DRIVERS_MISC=y
 CONFIG_TARGET_ROCKPI4_RK3399=y
 CONFIG_SYS_LOAD_ADDR=0x800800
 CONFIG_SF_DEFAULT_BUS=1
@@ -25,6 +26,8 @@ CONFIG_DEFAULT_FDT_FILE="rockchip/rk3399-rock-4se.dtb"
 CONFIG_DISPLAY_BOARDINFO_LATE=y
 CONFIG_SPL_MAX_SIZE=0x40000
 # CONFIG_SPL_RAW_IMAGE_SUPPORT is not set
+CONFIG_SPL_I2C=y
+CONFIG_SPL_POWER=y
 CONFIG_SPL_SPI_LOAD=y
 CONFIG_SYS_SPI_U_BOOT_OFFS=0xE0000
 CONFIG_TPL=y
@@ -52,6 +55,7 @@ CONFIG_ROCKCHIP_GPIO=y
 CONFIG_SYS_I2C_ROCKCHIP=y
 CONFIG_LED=y
 CONFIG_LED_GPIO=y
+CONFIG_SPL_ROCKCHIP_IODOMAIN=y
 CONFIG_MMC_DW=y
 CONFIG_MMC_DW_ROCKCHIP=y
 CONFIG_MMC_SDHCI=y
@@ -70,8 +74,11 @@ CONFIG_NVME_PCI=y
 CONFIG_PHY_ROCKCHIP_INNO_USB2=y
 CONFIG_PHY_ROCKCHIP_TYPEC=y
 CONFIG_PMIC_RK8XX=y
+CONFIG_SPL_PMIC_RK8XX=y
+CONFIG_SPL_DM_REGULATOR=y
 CONFIG_REGULATOR_PWM=y
 CONFIG_REGULATOR_RK8XX=y
+CONFIG_SPL_REGULATOR_RK8XX=y
 CONFIG_PWM_ROCKCHIP=y
 CONFIG_RAM_ROCKCHIP_LPDDR4=y
 CONFIG_SCSI=y
diff --git a/configs/rock-pi-4-rk3399_defconfig b/configs/rock-pi-4-rk3399_defconfig
index e5c9072c27f..fe120db9b8c 100644
--- a/configs/rock-pi-4-rk3399_defconfig
+++ b/configs/rock-pi-4-rk3399_defconfig
@@ -9,6 +9,7 @@ CONFIG_DEFAULT_DEVICE_TREE="rockchip/rk3399-rock-pi-4a"
 CONFIG_DM_RESET=y
 CONFIG_ROCKCHIP_RK3399=y
 CONFIG_ROCKCHIP_SPI_IMAGE=y
+CONFIG_SPL_DRIVERS_MISC=y
 CONFIG_TARGET_ROCKPI4_RK3399=y
 CONFIG_SYS_LOAD_ADDR=0x800800
 CONFIG_SF_DEFAULT_BUS=1
@@ -25,6 +26,8 @@ CONFIG_DEFAULT_FDT_FILE="rockchip/rk3399-rock-pi-4a.dtb"
 CONFIG_DISPLAY_BOARDINFO_LATE=y
 CONFIG_SPL_MAX_SIZE=0x40000
 # CONFIG_SPL_RAW_IMAGE_SUPPORT is not set
+CONFIG_SPL_I2C=y
+CONFIG_SPL_POWER=y
 CONFIG_SPL_SPI_LOAD=y
 CONFIG_SYS_SPI_U_BOOT_OFFS=0xE0000
 CONFIG_SPL_ATF_NO_PLATFORM_PARAM=y
@@ -53,6 +56,7 @@ CONFIG_ROCKCHIP_GPIO=y
 CONFIG_SYS_I2C_ROCKCHIP=y
 CONFIG_LED=y
 CONFIG_LED_GPIO=y
+CONFIG_SPL_ROCKCHIP_IODOMAIN=y
 CONFIG_MMC_DW=y
 CONFIG_MMC_DW_ROCKCHIP=y
 CONFIG_MMC_SDHCI=y
@@ -71,8 +75,11 @@ CONFIG_NVME_PCI=y
 CONFIG_PHY_ROCKCHIP_INNO_USB2=y
 CONFIG_PHY_ROCKCHIP_TYPEC=y
 CONFIG_PMIC_RK8XX=y
+CONFIG_SPL_PMIC_RK8XX=y
+CONFIG_SPL_DM_REGULATOR=y
 CONFIG_REGULATOR_PWM=y
 CONFIG_REGULATOR_RK8XX=y
+CONFIG_SPL_REGULATOR_RK8XX=y
 CONFIG_PWM_ROCKCHIP=y
 CONFIG_RAM_ROCKCHIP_LPDDR4=y
 CONFIG_SCSI=y
diff --git a/configs/rock-pi-4c-rk3399_defconfig b/configs/rock-pi-4c-rk3399_defconfig
index 4be7b0f8130..1a37190d077 100644
--- a/configs/rock-pi-4c-rk3399_defconfig
+++ b/configs/rock-pi-4c-rk3399_defconfig
@@ -9,6 +9,7 @@ CONFIG_DEFAULT_DEVICE_TREE="rockchip/rk3399-rock-pi-4c"
 CONFIG_DM_RESET=y
 CONFIG_ROCKCHIP_RK3399=y
 CONFIG_ROCKCHIP_SPI_IMAGE=y
+CONFIG_SPL_DRIVERS_MISC=y
 CONFIG_TARGET_ROCKPI4_RK3399=y
 CONFIG_SYS_LOAD_ADDR=0x800800
 CONFIG_SF_DEFAULT_BUS=1
@@ -25,6 +26,8 @@ CONFIG_DEFAULT_FDT_FILE="rockchip/rk3399-rock-pi-4c.dtb"
 CONFIG_DISPLAY_BOARDINFO_LATE=y
 CONFIG_SPL_MAX_SIZE=0x40000
 # CONFIG_SPL_RAW_IMAGE_SUPPORT is not set
+CONFIG_SPL_I2C=y
+CONFIG_SPL_POWER=y
 CONFIG_SPL_SPI_LOAD=y
 CONFIG_SYS_SPI_U_BOOT_OFFS=0xE0000
 CONFIG_SPL_ATF_NO_PLATFORM_PARAM=y
@@ -53,6 +56,7 @@ CONFIG_ROCKCHIP_GPIO=y
 CONFIG_SYS_I2C_ROCKCHIP=y
 CONFIG_LED=y
 CONFIG_LED_GPIO=y
+CONFIG_SPL_ROCKCHIP_IODOMAIN=y
 CONFIG_MMC_DW=y
 CONFIG_MMC_DW_ROCKCHIP=y
 CONFIG_MMC_SDHCI=y
@@ -71,8 +75,11 @@ CONFIG_NVME_PCI=y
 CONFIG_PHY_ROCKCHIP_INNO_USB2=y
 CONFIG_PHY_ROCKCHIP_TYPEC=y
 CONFIG_PMIC_RK8XX=y
+CONFIG_SPL_PMIC_RK8XX=y
+CONFIG_SPL_DM_REGULATOR=y
 CONFIG_REGULATOR_PWM=y
 CONFIG_REGULATOR_RK8XX=y
+CONFIG_SPL_REGULATOR_RK8XX=y
 CONFIG_PWM_ROCKCHIP=y
 CONFIG_RAM_ROCKCHIP_LPDDR4=y
 CONFIG_SCSI=y

---
base-commit: 05ef32987d314efbc811b99c6bf53815cf192727
change-id: 20261103-b4-rock-pi-4-spl-iodomain-f6230f4d5eac

Best regards,
-- 
Igor Velkov <iav@iav.lv>

