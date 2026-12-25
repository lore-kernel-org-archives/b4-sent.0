From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 26 Dec 2026 00:24:35 +0100
Subject: [PATCH RFC 4/6] rockchip: boot_mode: Add opt-in SARADC download
 key
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-rockchip-download-key-v1-4-8820397a9455@pardini.net>
References: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
In-Reply-To: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5699; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=/rmEG8wV7vhLMkF35g2sV3mcuKeaNJDFLc6uDTa9fkM=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvsy3TC/ESewVt6gDd/5fITdLJ5ovKhp3BET9
 myUCynVIQuJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MgAKCRA7Xj/jnsft
 6afxB/4lMUlOaGa7DXDAHODl9KBHSnmzu+KR4zuSfxsKyJv0fQgh5wSNP74XGDjZ7rPsRdWeUDR
 s2gnY990I9lSqjfcGGWJm8kKQdBneX+g90WNxsLHRw5c4obaoqqcN18c/fE3XyGvU4lzip/HaP9
 XxhsVMke6I8ooUJ6emSf6gsILJvQHYh+gteOBzQBv7yWGIQGgSW7SaPAU9OmIrZhHFcgyYF4bc6
 qJ84MDFBCqV3ojZDkW9zgiqF/zspd34r5gcBm+gm8EMuaZR/BglI9dOR71Qn6umpJnk35iHU5QL
 px7XLXgVOakxDOcFIJkxOgF90a3VAgYEu0lswwW6q4Ya4xsl
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rockchip_dnl_key_pressed() reads channel 1 of an ADC device whose name
starts with "saradc" and treats a raw value of 0-30 as pressed.

Two things keep this from working on newer SoCs:

- The SARADC node is named "adc@..." in newer device trees, so no
  device is found and the key is silently ignored.
- KEY_DOWN_MAX_VAL was written for a 10-bit SARADC (about 3% of full
  scale). The SARADC is 10-bit on e.g. RK3399, RK3568, RK3528 and
  RK3562, but 12-bit on RK3576 and RK3588 and 13-bit on RV1126B and
  RK3538, so a pressed key reads well above 30 there. With the key
  pressed:

    Mekotronics R58X-Pro (RK3588, 12-bit): 42 (4088 released)
    Mekotronics R35 (RK3539, 13-bit):      91 (8190 released)

Simply matching any Rockchip SARADC would start sampling channel 1 on
boards where it was never read before, and channel 1 is not a key on
every board. So keep the existing behavior as the default, and add an
opt-in instead:

- ROCKCHIP_RECOVERY_ADC: find the SARADC by driver, read
  ROCKCHIP_RECOVERY_ADC_CHANNEL (default 1).
- ROCKCHIP_RECOVERY_ADC_MAX_MV: pressed if the channel reads at most
  this many mV; the default 0 scales KEY_DOWN_MAX_VAL to the resolution
  of the SARADC instead (0-30 for 10-bit, 0-120 for 12-bit, 0-240 for
  13-bit).

With ROCKCHIP_RECOVERY_ADC, the reading and the pressed range are
printed on every boot, so a key that is not detected is easy to debug:

  download key: adc@fec10000 channel 1 = 4088 (pressed if 0-120)

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm/mach-rockchip/Kconfig     | 28 ++++++++++++++++
 arch/arm/mach-rockchip/boot_mode.c | 65 +++++++++++++++++++++++++++++++++++++-
 2 files changed, 92 insertions(+), 1 deletion(-)

diff --git a/arch/arm/mach-rockchip/Kconfig b/arch/arm/mach-rockchip/Kconfig
index 13b53fdac2a..25a59f45be9 100644
--- a/arch/arm/mach-rockchip/Kconfig
+++ b/arch/arm/mach-rockchip/Kconfig
@@ -695,6 +695,34 @@ config ROCKCHIP_RECOVERY_ACTION_ARGS
 	  The "<devtype> <dev>" arguments passed to ums or rockusb by the
 	  ums and rockusb recovery actions, e.g. "mmc 0".
 
+config ROCKCHIP_RECOVERY_ADC
+	bool "Read the download key from a configurable SARADC channel"
+	depends on ADC && SARADC_ROCKCHIP
+	help
+	  Read the download key from the Rockchip SARADC channel set in
+	  ROCKCHIP_RECOVERY_ADC_CHANNEL, with a threshold that works for
+	  any SARADC resolution (10, 12 or 13 bits).
+
+	  When disabled, the download key is read as before: only from an
+	  ADC device named "saradc*", channel 1, pressed if the raw value
+	  is 0-30.
+
+config ROCKCHIP_RECOVERY_ADC_CHANNEL
+	int "SARADC channel of the download key"
+	depends on ROCKCHIP_RECOVERY_ADC
+	default 1
+
+config ROCKCHIP_RECOVERY_ADC_MAX_MV
+	int "Highest SARADC voltage (mV) for a pressed download key"
+	depends on ROCKCHIP_RECOVERY_ADC
+	default 0
+	help
+	  The download key is pressed when the channel reads at most this
+	  many mV. This needs the SARADC reference voltage (vref-supply or
+	  vdd-microvolts in the device tree). 0 uses 30/1024 of the full
+	  scale instead (raw 0-30 on a 10-bit SARADC, 0-120 on 12-bit,
+	  0-240 on 13-bit), which needs no reference voltage.
+
 config ROCKCHIP_RK8XX_DISABLE_BOOT_ON_POWERON
 	bool "Disable device boot on power plug-in"
 	depends on PMIC_RK8XX
diff --git a/arch/arm/mach-rockchip/boot_mode.c b/arch/arm/mach-rockchip/boot_mode.c
index 60e11ec0863..4b53b1ebf69 100644
--- a/arch/arm/mach-rockchip/boot_mode.c
+++ b/arch/arm/mach-rockchip/boot_mode.c
@@ -51,9 +51,72 @@ static void rockchip_reset_to_dnl_mode(void)
 #define KEY_DOWN_MIN_VAL	0
 #define KEY_DOWN_MAX_VAL	30
 
+#if CONFIG_IS_ENABLED(ROCKCHIP_RECOVERY_ADC)
+/*
+ * KEY_DOWN_MAX_VAL was written for a 10-bit SARADC. Newer SARADCs have a
+ * 12-bit (e.g. RK3576, RK3588) or 13-bit (e.g. RV1126B, RK3538) resolution,
+ * so scale it to the resolution of the device, or use a voltage threshold.
+ */
+static int rockchip_dnl_key_adc_pressed(void)
+{
+	const int channel = CONFIG_ROCKCHIP_RECOVERY_ADC_CHANNEL;
+	const int max_mv = CONFIG_ROCKCHIP_RECOVERY_ADC_MAX_MV;
+	unsigned int val, mask, max;
+	struct udevice *dev;
+	struct uclass *uc;
+	int ret, uv;
+
+	ret = uclass_get(UCLASS_ADC, &uc);
+	if (ret)
+		return false;
+
+	ret = -ENODEV;
+	uclass_foreach_dev(dev, uc) {
+		if (!strcmp(dev->driver->name, "rockchip_saradc")) {
+			ret = adc_channel_single_shot(dev->name, channel, &val);
+			break;
+		}
+	}
+
+	if (ret == -ENODEV) {
+		pr_warn("%s: no saradc device found\n", __func__);
+		return false;
+	} else if (ret) {
+		pr_err("%s: %s channel %d read failed: %d\n", __func__,
+		       dev->name, channel, ret);
+		return false;
+	}
+
+	if (max_mv > 0) {
+		ret = adc_raw_to_uV(dev, val, &uv);
+		if (ret) {
+			pr_err("%s: %s: no reference voltage: %d\n", __func__,
+			       dev->name, ret);
+			return false;
+		}
+
+		printf("download key: %s channel %d = %d mV (pressed if <= %d mV)\n",
+		       dev->name, channel, uv / 1000, max_mv);
+
+		return uv <= max_mv * 1000;
+	}
+
+	max = KEY_DOWN_MAX_VAL;
+	if (!adc_data_mask(dev, &mask) && mask > 0x3ff)
+		max = KEY_DOWN_MAX_VAL * (mask + 1) / 1024;
+
+	printf("download key: %s channel %d = %u (pressed if %u-%u)\n",
+	       dev->name, channel, val, KEY_DOWN_MIN_VAL, max);
+
+	return val <= max;
+}
+#endif
+
 __weak int rockchip_dnl_key_pressed(void)
 {
-#if CONFIG_IS_ENABLED(ADC)
+#if CONFIG_IS_ENABLED(ROCKCHIP_RECOVERY_ADC)
+	return rockchip_dnl_key_adc_pressed();
+#elif CONFIG_IS_ENABLED(ADC)
 	unsigned int val;
 	struct udevice *dev;
 	struct uclass *uc;

-- 
2.56.1

