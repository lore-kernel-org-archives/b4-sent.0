From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:34 +0100
Subject: [PATCH RFC 3/6] rockchip: boot_mode: Add download key actions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-3-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4764; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=Jvd4kAB4KNEpGF7X2b/KKRLrrJUwu9FMXsRPDb6fW1E=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvsynijsVjm5RToswFjL2v/KFj+Lyx3LYOIBG
 R2gBADNNOeJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MgAKCRA7Xj/jnsft
 6dioCACoWebdnlD1D9MINRiiPmeBb2sbct5KTKFS7GHJgs3NfOa+KlmpSeIc9bGZn3iUSl/906I
 pF+cXCUiuK7OFwE6Bd8S3KTkYqCFS7Qs4jA/Ey+TZKBL35pCVbEjsoz0SPI3g5lRnnhrKz59C4O
 FiEZtvUxHspR/g8lK0Gkl3QQS3LPuWQR0kq0IZmQcfyRUJMblQN7x/xVDRRoDXsLnod0uwYThQP
 fylUSAT3UfasURlMbW7WHhjpekA6Rnm1LtN5JKSaWohS745Fui6IWf/SKOQUt+BYcHv5PmgY8OO
 MT5Sw3Ll2qO7PpPFrQstWrjm0CrpZ+AMi88lI9/GaxUhkjBJ
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The download key always resets to BootROM download (MaskROM) mode.
That needs a USB host with rkdeveloptool or RKDevTool and a loader,
while a board that already runs U-Boot can just as well export its
eMMC over USB itself.

Add a Kconfig choice for what the download key does: reset to BootROM
download mode (default, as before), run "ums 0 <args>" or run
"rockusb 0 <args>", with the arguments in
ROCKCHIP_RECOVERY_ACTION_ARGS (default "mmc 0"). The ums and rockusb
actions run right away from setup_boot_mode(), without a reset, and
boot continues when they are interrupted with Ctrl-C.

setup_boot_mode() runs before cli_init(), so run them through the simple
command parser: Hush is not set up yet, and the modern one would use a
NULL pointer.

The BOOT_UMS boot mode is left as is.

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm/mach-rockchip/Kconfig     | 37 +++++++++++++++++++++++++++
 arch/arm/mach-rockchip/boot_mode.c | 51 +++++++++++++++++++++++++++++++++++++-
 2 files changed, 87 insertions(+), 1 deletion(-)

diff --git a/arch/arm/mach-rockchip/Kconfig b/arch/arm/mach-rockchip/Kconfig
index 5d22af3b3fe..13b53fdac2a 100644
--- a/arch/arm/mach-rockchip/Kconfig
+++ b/arch/arm/mach-rockchip/Kconfig
@@ -658,6 +658,43 @@ config ROCKCHIP_BOOT_MODE_REG
 	  The Soc will enter to different boot mode(defined in asm/arch-rockchip/boot_mode.h)
 	  according to the value from this register.
 
+choice
+	prompt "Action when the download key is pressed at boot"
+	default ROCKCHIP_RECOVERY_ACTION_BOOTROM
+	help
+	  What U-Boot proper does when it finds the download (recovery) key
+	  pressed at boot.
+
+config ROCKCHIP_RECOVERY_ACTION_BOOTROM
+	bool "Reset to BootROM download (MaskROM) mode"
+	help
+	  Write BOOT_BROM_DOWNLOAD to the boot mode register and reset, so
+	  the BootROM enters download (MaskROM) mode.
+
+config ROCKCHIP_RECOVERY_ACTION_UMS
+	bool "Export a block device as USB mass storage (ums)"
+	depends on CMD_USB_MASS_STORAGE
+	help
+	  Run "ums 0 <ROCKCHIP_RECOVERY_ACTION_ARGS>". Boot continues when
+	  ums is interrupted with Ctrl-C.
+
+config ROCKCHIP_RECOVERY_ACTION_ROCKUSB
+	bool "Export a block device over Rockchip USB (rockusb)"
+	depends on CMD_ROCKUSB
+	help
+	  Run "rockusb 0 <ROCKCHIP_RECOVERY_ACTION_ARGS>", for use with
+	  rkdeveloptool. Boot continues when rockusb is interrupted with
+	  Ctrl-C.
+
+endchoice
+
+config ROCKCHIP_RECOVERY_ACTION_ARGS
+	string "Device for the ums and rockusb recovery actions"
+	default "mmc 0"
+	help
+	  The "<devtype> <dev>" arguments passed to ums or rockusb by the
+	  ums and rockusb recovery actions, e.g. "mmc 0".
+
 config ROCKCHIP_RK8XX_DISABLE_BOOT_ON_POWERON
 	bool "Disable device boot on power plug-in"
 	depends on PMIC_RK8XX
diff --git a/arch/arm/mach-rockchip/boot_mode.c b/arch/arm/mach-rockchip/boot_mode.c
index 35ee33b3cd8..60e11ec0863 100644
--- a/arch/arm/mach-rockchip/boot_mode.c
+++ b/arch/arm/mach-rockchip/boot_mode.c
@@ -5,6 +5,7 @@
 
 #include <adc.h>
 #include <bootstage.h>
+#include <cli.h>
 #include <command.h>
 #include <env.h>
 #include <log.h>
@@ -87,6 +88,54 @@ __weak int rockchip_dnl_key_pressed(void)
 #endif
 }
 
+enum rockchip_recovery_action {
+	RECOVERY_ACTION_BOOTROM,
+	RECOVERY_ACTION_UMS,
+	RECOVERY_ACTION_ROCKUSB,
+};
+
+static enum rockchip_recovery_action rockchip_recovery_action(const char **args)
+{
+	*args = CONFIG_ROCKCHIP_RECOVERY_ACTION_ARGS;
+
+	if (IS_ENABLED(CONFIG_ROCKCHIP_RECOVERY_ACTION_UMS))
+		return RECOVERY_ACTION_UMS;
+	if (IS_ENABLED(CONFIG_ROCKCHIP_RECOVERY_ACTION_ROCKUSB))
+		return RECOVERY_ACTION_ROCKUSB;
+
+	return RECOVERY_ACTION_BOOTROM;
+}
+
+static void rockchip_recovery_run(const char *cmd, const char *args)
+{
+	char buf[64];
+
+	snprintf(buf, sizeof(buf), "%s 0 %s", cmd, args);
+	printf("running \"%s\" ...\n", buf);
+	/* This runs before cli_init(): the Hush parser is not set up yet */
+	cli_simple_run_command(buf, 0);
+}
+
+static void rockchip_recovery(void)
+{
+	enum rockchip_recovery_action action;
+	const char *args;
+
+	action = rockchip_recovery_action(&args);
+
+	switch (action) {
+	case RECOVERY_ACTION_UMS:
+		rockchip_recovery_run("ums", args);
+		break;
+	case RECOVERY_ACTION_ROCKUSB:
+		rockchip_recovery_run("rockusb", args);
+		break;
+	default:
+		rockchip_reset_to_dnl_mode();
+		break;
+	}
+}
+
 #if CONFIG_IS_ENABLED(ROCKCHIP_HANG_TO_BROM)
 void show_boot_progress(int val)
 {
@@ -99,7 +148,7 @@ static void rockchip_dnl_mode_check(void)
 {
 	if (rockchip_dnl_key_pressed()) {
 		puts("download key pressed, ");
-		rockchip_reset_to_dnl_mode();
+		rockchip_recovery();
 	}
 }
 

-- 
2.56.1

