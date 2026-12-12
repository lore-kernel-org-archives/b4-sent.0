From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:16 -0800
Subject: [PATCH 10/10] pinephone-pro-rk3399: Enable display, buttons, USB
 gadget and bootmenu
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-10-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=4778;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=b0NmXgFAHMQpTpdbkD59IsGzK6kRpKYQFh2k66VSHuY=;
 b=7HinOGm5uRKcYvtTBTBAR1Jb4b+mAL1cIMHpk4yEOBF4chUFADvtdaej3qrbCUYOHyfvPhPL9
 Ze7sivJREmQALCPyNNEtf3ZHYKuq0IAFidNMXRRkVpgmfMMYcDqyN7W
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Make U-Boot usable on the phone without a serial console:

- Display: drive the HX8394 MIPI-DSI panel with dw_mipi_dsi_rockchip.
  Use the 12x22 font so bootmenu lines fit the 720 pixel wide screen.
- Buttons: volume up/down and power act as up/down/enter.
- USB: enable the USB-C port in the -u-boot.dtsi
  (rk3399-pinephone-pro.dts does not enable it yet), using only its
  USB 2.0 PHY, for UMS (eMMC, microSD) and DFU (SPI flash).
- Boot menu: replaces the autoboot prompt. It offers booting the first
  OS found, picking from all OSes found, UMS, DFU, reboot and power
  off. CMD_EFICONFIG is disabled so that bootmenu does not add UEFI
  entries for whole disks.
- MaskROM: enable ROCKCHIP_MASKROM_IMAGE so that the defconfig also
  builds u-boot-rockchip-maskrom.bin for "rkdeveloptool db".

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 arch/arm/dts/rk3399-pinephone-pro-u-boot.dtsi | 19 +++++++++++++++++++
 configs/pinephone-pro-rk3399_defconfig        | 17 +++++++++++++++++
 include/configs/pinephone-pro-rk3399.h        | 12 ++++++++++--
 3 files changed, 46 insertions(+), 2 deletions(-)

diff --git a/arch/arm/dts/rk3399-pinephone-pro-u-boot.dtsi b/arch/arm/dts/rk3399-pinephone-pro-u-boot.dtsi
index 7438bec4ee6..f2527394d17 100644
--- a/arch/arm/dts/rk3399-pinephone-pro-u-boot.dtsi
+++ b/arch/arm/dts/rk3399-pinephone-pro-u-boot.dtsi
@@ -20,3 +20,22 @@
 		bootph-some-ram;
 	};
 };
+
+&u2phy0 {
+	status = "okay";
+};
+
+&u2phy0_otg {
+	status = "okay";
+};
+
+&usbdrd3_0 {
+	status = "okay";
+};
+
+&usbdrd_dwc3_0 {
+	maximum-speed = "high-speed";
+	phys = <&u2phy0_otg>;
+	phy-names = "usb2-phy";
+	status = "okay";
+};
diff --git a/configs/pinephone-pro-rk3399_defconfig b/configs/pinephone-pro-rk3399_defconfig
index 81bc6d5400d..ba52c2a7ec0 100644
--- a/configs/pinephone-pro-rk3399_defconfig
+++ b/configs/pinephone-pro-rk3399_defconfig
@@ -10,6 +10,7 @@ CONFIG_DEFAULT_DEVICE_TREE="rockchip/rk3399-pinephone-pro"
 CONFIG_DM_RESET=y
 CONFIG_ROCKCHIP_RK3399=y
 CONFIG_ROCKCHIP_SPI_IMAGE=y
+CONFIG_ROCKCHIP_MASKROM_IMAGE=y
 CONFIG_TARGET_PINEPHONE_PRO_RK3399=y
 CONFIG_SYS_LOAD_ADDR=0x800800
 CONFIG_SF_DEFAULT_BUS=1
@@ -19,6 +20,7 @@ CONFIG_SPL_SPI_FLASH_SUPPORT=y
 CONFIG_SPL_SPI=y
 CONFIG_DEBUG_UART=y
 CONFIG_BOOTDELAY=3
+CONFIG_AUTOBOOT_MENU_SHOW=y
 CONFIG_USE_PREBOOT=y
 CONFIG_DEFAULT_FDT_FILE="rockchip/rk3399-pinephone-pro.dtb"
 CONFIG_DISPLAY_BOARDINFO_LATE=y
@@ -29,12 +31,17 @@ CONFIG_SYS_SPI_U_BOOT_OFFS=0xE0000
 CONFIG_SPL_ATF_NO_PLATFORM_PARAM=y
 CONFIG_TPL=y
 CONFIG_CMD_BOOTZ=y
+CONFIG_CMD_BOOTMENU=y
+CONFIG_CMD_DFU=y
 CONFIG_CMD_GPIO=y
 CONFIG_CMD_GPT=y
 CONFIG_CMD_I2C=y
 CONFIG_CMD_MMC=y
+CONFIG_CMD_POWEROFF=y
 CONFIG_CMD_USB=y
+CONFIG_CMD_USB_MASS_STORAGE=y
 # CONFIG_CMD_SETEXPR is not set
+# CONFIG_CMD_EFICONFIG is not set
 CONFIG_CMD_TIME=y
 CONFIG_CMD_PMIC=y
 CONFIG_CMD_REGULATOR=y
@@ -42,8 +49,12 @@ CONFIG_SPL_OF_CONTROL=y
 CONFIG_OF_SPL_REMOVE_PROPS="clock-names interrupt-parent assigned-clocks assigned-clock-rates assigned-clock-parents"
 CONFIG_ENV_IS_IN_SPI_FLASH=y
 CONFIG_ENV_RELOC_GD_ENV_ADDR=y
+CONFIG_BUTTON_REMAP_PHONE_KEYS=y
+CONFIG_BUTTON_ADC=y
+CONFIG_DFU_SF=y
 CONFIG_ROCKCHIP_GPIO=y
 CONFIG_SYS_I2C_ROCKCHIP=y
+CONFIG_BUTTON_KEYBOARD=y
 CONFIG_LED=y
 CONFIG_LED_GPIO=y
 CONFIG_MMC_DW=y
@@ -80,8 +91,14 @@ CONFIG_SYS_USB_EVENT_POLL_VIA_INT_QUEUE=y
 CONFIG_USB_HOST_ETHER=y
 CONFIG_USB_ETHER_ASIX=y
 CONFIG_USB_ETHER_RTL8152=y
+CONFIG_USB_GADGET=y
 CONFIG_VIDEO=y
+# CONFIG_VIDEO_FONT_8X16 is not set
+CONFIG_VIDEO_FONT_SUN12X22=y
+CONFIG_VIDEO_LCD_HIMAX_HX8394=y
 CONFIG_DISPLAY=y
 CONFIG_VIDEO_ROCKCHIP=y
 CONFIG_DISPLAY_ROCKCHIP_EDP=y
+CONFIG_DISPLAY_ROCKCHIP_DW_MIPI=y
+CONFIG_VIDEO_BRIDGE=y
 CONFIG_ERRNO_STR=y
diff --git a/include/configs/pinephone-pro-rk3399.h b/include/configs/pinephone-pro-rk3399.h
index 9cd44473439..ba448de63fc 100644
--- a/include/configs/pinephone-pro-rk3399.h
+++ b/include/configs/pinephone-pro-rk3399.h
@@ -8,9 +8,17 @@
 #define __PINEPHONE_PRO_RK3399_H
 
 #define ROCKCHIP_DEVICE_SETTINGS \
-		"stdin=serial,usbkbd\0" \
+		"stdin=serial,usbkbd,button-kbd\0" \
 		"stdout=serial,vidconsole\0" \
-		"stderr=serial,vidconsole\0"
+		"stderr=serial,vidconsole\0" \
+		"dfu_alt_info=sf 1:0=spi-nor raw 0 0x1000000\0" \
+		"bootmenu_0=Boot OS (auto)=bootflow scan -b; bootmenu -1\0" \
+		"bootmenu_1=Select OS=bootflow scan -mbt; bootmenu -1\0" \
+		"bootmenu_2=USB Mass Storage (eMMC)=ums 0 mmc 0\0" \
+		"bootmenu_3=USB Mass Storage (microSD)=ums 0 mmc 1\0" \
+		"bootmenu_4=Flash SPI-NOR (DFU)=dfu 0\0" \
+		"bootmenu_5=Reboot=reset\0" \
+		"bootmenu_6=Power off=poweroff\0"
 
 #include <configs/rk3399_common.h>
 

-- 
2.56.1

