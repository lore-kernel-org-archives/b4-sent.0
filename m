From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:36 +0100
Subject: [PATCH RFC 5/6] rockchip: boot_mode: Support a recovery button in
 /options/u-boot
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-5-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5557; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=XXeUWeZuYkzsjP/Ir3o+t/Ccwdl4Wrhve/1oQHbf1XU=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvszMt7RR6bTNpDw8SGfVRuVh4HHJm/oI2zYT
 Qcqd7Q2e3SJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MwAKCRA7Xj/jnsft
 6emtCACEV9gyiCmILwwYOOBPVxkYH/GHzxw2mgoL14xzIYladxcR4F9Xykoe+OBJYQj3rOd1ZVF
 Tln6bAefAqGJS5wzrPMU8+OHPwUol75aQ/OOFt9TcP07pgM6z/6uxKoToQXNKlro2gYEwgpuEQN
 2X3UXNldEwgfaAo0TtJOwanENZT4PaeZxP6ysUr6CbiNgJGL8LGqAMrc3zjlqxtwTAaH1b5i8U7
 vJI7vX7Dya1mwxXPfCpfLjIZRaB0O34g2GQStDs3wyqpfa8G627A3j7mcetkGpVjpquemM4BKPi
 YdbfD9hqVLzhst9LOrE8wTU/IyTgdcyBICw1ah4l/KFnbxgK
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Which ADC channel (or GPIO) the download key is on, and what a pressed
key reads, is board specific. The device tree already describes such
keys as buttons, e.g. an adc-keys node with a press-threshold-microvolt,
so let a board point at one instead.

Read the download key from the button referenced by the recovery-button
property of /options/u-boot, using the button uclass, before the ADC
paths. A board -u-boot.dtsi can reference a button from the upstream
DTS by path, so no label is needed:

  / {
  	options {
  		u-boot {
  			recovery-button = <&{/adc-keys/button-recovery}>;
  		};
  	};
  };

The optional recovery-action ("bootrom", "ums" or "rockusb") and
recovery-action-args properties override the Kconfig action and its
arguments.

Boards without a recovery-button keep the current behavior.

Suggested-by: Jonas Karlman <jonas@kwiboo.se>
Suggested-by: Tianling Shen <cnsztl@gmail.com>
Link: https://lore.kernel.org/r/20260610030154.173455-1-cnsztl@gmail.com
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm/mach-rockchip/Kconfig     | 11 ++++--
 arch/arm/mach-rockchip/boot_mode.c | 71 ++++++++++++++++++++++++++++++++++++++
 2 files changed, 79 insertions(+), 3 deletions(-)

diff --git a/arch/arm/mach-rockchip/Kconfig b/arch/arm/mach-rockchip/Kconfig
index 25a59f45be9..c11b6405327 100644
--- a/arch/arm/mach-rockchip/Kconfig
+++ b/arch/arm/mach-rockchip/Kconfig
@@ -665,6 +665,10 @@ choice
 	  What U-Boot proper does when it finds the download (recovery) key
 	  pressed at boot.
 
+	  The recovery-action ("bootrom", "ums" or "rockusb") and
+	  recovery-action-args properties of /options/u-boot in the device
+	  tree override this and ROCKCHIP_RECOVERY_ACTION_ARGS.
+
 config ROCKCHIP_RECOVERY_ACTION_BOOTROM
 	bool "Reset to BootROM download (MaskROM) mode"
 	help
@@ -703,9 +707,10 @@ config ROCKCHIP_RECOVERY_ADC
 	  ROCKCHIP_RECOVERY_ADC_CHANNEL, with a threshold that works for
 	  any SARADC resolution (10, 12 or 13 bits).
 
-	  When disabled, the download key is read as before: only from an
-	  ADC device named "saradc*", channel 1, pressed if the raw value
-	  is 0-30.
+	  A recovery-button in /options/u-boot in the device tree takes
+	  precedence. When neither is set, the download key is read as
+	  before: only from an ADC device named "saradc*", channel 1,
+	  pressed if the raw value is 0-30.
 
 config ROCKCHIP_RECOVERY_ADC_CHANNEL
 	int "SARADC channel of the download key"
diff --git a/arch/arm/mach-rockchip/boot_mode.c b/arch/arm/mach-rockchip/boot_mode.c
index 4b53b1ebf69..231e77339f1 100644
--- a/arch/arm/mach-rockchip/boot_mode.c
+++ b/arch/arm/mach-rockchip/boot_mode.c
@@ -5,6 +5,7 @@
 
 #include <adc.h>
 #include <bootstage.h>
+#include <button.h>
 #include <cli.h>
 #include <command.h>
 #include <env.h>
@@ -12,6 +13,7 @@
 #include <asm/io.h>
 #include <asm/arch-rockchip/boot_mode.h>
 #include <dm/device.h>
+#include <dm/ofnode.h>
 #include <dm/uclass.h>
 #include <linux/printk.h>
 
@@ -112,8 +114,53 @@ static int rockchip_dnl_key_adc_pressed(void)
 }
 #endif
 
+/*
+ * Read the download key from the button referenced by the recovery-button
+ * property of /options/u-boot, e.g. in a board -u-boot.dtsi:
+ *
+ *	/ {
+ *		options {
+ *			u-boot {
+ *				recovery-button = <&{/adc-keys/button-recovery}>;
+ *			};
+ *		};
+ *	};
+ *
+ * Return: 1 if pressed, 0 if not, -ENOENT if no recovery-button is set.
+ */
+static int rockchip_dnl_key_button_pressed(void)
+{
+	struct udevice *dev;
+	enum button_state_t state;
+	ofnode node;
+	int ret;
+
+	if (!CONFIG_IS_ENABLED(BUTTON) ||
+	    ofnode_options_get_by_phandle("recovery-button", &node))
+		return -ENOENT;
+
+	ret = uclass_get_device_by_ofnode(UCLASS_BUTTON, node, &dev);
+	if (ret) {
+		pr_err("%s: recovery-button %s is not a button: %d\n",
+		       __func__, ofnode_get_name(node), ret);
+		return 0;
+	}
+
+	state = button_get_state(dev);
+	printf("download key: %s %s\n", dev->name,
+	       state == BUTTON_ON ? "pressed" : "released");
+
+	return state == BUTTON_ON;
+}
+
 __weak int rockchip_dnl_key_pressed(void)
 {
+	int pressed;
+
+	pressed = rockchip_dnl_key_button_pressed();
+	if (pressed >= 0)
+		return pressed;
+
 #if CONFIG_IS_ENABLED(ROCKCHIP_RECOVERY_ADC)
 	return rockchip_dnl_key_adc_pressed();
 #elif CONFIG_IS_ENABLED(ADC)
@@ -157,10 +204,34 @@ enum rockchip_recovery_action {
 	RECOVERY_ACTION_ROCKUSB,
 };
 
+/*
+ * The recovery-action and recovery-action-args properties of
+ * /options/u-boot override the Kconfig action and arguments.
+ */
 static enum rockchip_recovery_action rockchip_recovery_action(const char **args)
 {
+	const char *action, *dt_args;
+
 	*args = CONFIG_ROCKCHIP_RECOVERY_ACTION_ARGS;
 
+	dt_args = ofnode_options_read_str("recovery-action-args");
+	if (dt_args)
+		*args = dt_args;
+
+	action = ofnode_options_read_str("recovery-action");
+	if (action) {
+		if (!strcmp(action, "bootrom"))
+			return RECOVERY_ACTION_BOOTROM;
+		if (!strcmp(action, "ums") &&
+		    IS_ENABLED(CONFIG_CMD_USB_MASS_STORAGE))
+			return RECOVERY_ACTION_UMS;
+		if (!strcmp(action, "rockusb") && IS_ENABLED(CONFIG_CMD_ROCKUSB))
+			return RECOVERY_ACTION_ROCKUSB;
+
+		pr_warn("%s: recovery-action \"%s\" not supported\n",
+			__func__, action);
+	}
+
 	if (IS_ENABLED(CONFIG_ROCKCHIP_RECOVERY_ACTION_UMS))
 		return RECOVERY_ACTION_UMS;
 	if (IS_ENABLED(CONFIG_ROCKCHIP_RECOVERY_ACTION_ROCKUSB))

-- 
2.56.1

