From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:17:19 +0200
Subject: [PATCH RFC v2 23/55] pinctrl: qcom: spmi: Handle GPIOs and MPPs
 with one driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-spmi-pmic-flat-v2-23-93df25316059@oss.qualcomm.com>
References: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
In-Reply-To: <20261229-b4-spmi-pmic-flat-v2-0-93df25316059@oss.qualcomm.com>
To: Stephen Boyd <sboyd@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Bjorn Andersson <andersson@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Saravana Kannan <saravanak@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Srinivas Kandagatla <srini@kernel.org>, Amit Kucheria <amitk@kernel.org>, 
 Thara Gopinath <thara.gopinath@gmail.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Sebastian Reichel <sre@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Wim Van Sebroeck <wim@linux-watchdog.org>, 
 Guenter Roeck <linux@roeck-us.net>, Nam Tran <trannamatk@gmail.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-leds@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 mfd@lists.linux.dev, driver-core@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-iio@vger.kernel.org, 
 linux-rtc@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-watchdog@vger.kernel.org, linux-usb@vger.kernel.org, 
 linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=83199;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=l95YE4jdv8T/92EXyOc1Q3/JnwZiw2+ALfQeiLMCvy8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM90//38IbPgEPcnl/OvyvqpDElymyiaWIvXZf
 Y37HaqaRqiJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPdPwAKCRCLPIo+Aiko
 1RkKCACauZ1rqjkSSEL7kKNDZ2/eYMzVJXLPidZml7T+556QWGX9//iuTWN4QcwWzE6xmvuCDul
 mawjWWEMvgAMtKzJ0W0OCFRXgRNvFTS7yLCUyhfAgIRK2Lgd6vG8bsmOyHKVXvTEkPTAXJ84vS7
 WdYUt8fnKUoPVvF5tNwL6tNqLW5Jd0nHx+luCElwvnSMq/eDNyeU7lZREHZ4YWfxzt+mT09vKz9
 hiFbxl8eG+WEYrFmvUVrvTFwzyaLeaCVUh0sNwMvOQn1A3cGdDUwSg7YM/7fzkF9A9FMh+CDtMq
 mNR4zhIq3De0tNAx8XZ1c3souzXq6JEWT4ADYZsbqBdQU3VE
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPIO and MPP blocks of the Qualcomm SPMI PMICs share the register
layout of the common parts (the enable, mode, voltage and pull control,
the real time status), yet they are handled by two drivers which are
copies of each other. Every fix to the common code has to be made twice,
and in practice the copies drift apart: the MPP driver missed the fix of
the interrupt translation that the GPIO driver got in
commit d36a97736b2c ("pinctrl: qcom: spmi-gpio: correct parent irqspec
translation"), the check for a disabled pad in get() and the exclusive
handling of direction changes, and it lacked get_direction. All of them
had to be fixed separately for the MPPs.

Handle both with one driver, so that such issues are fixed in a single
place. Both kinds of pins use the same pad structure, with the common
fields followed by the type specific ones, and share the register
access, the GPIO chip callbacks, the handling of the generic pin
configuration parameters, the probe and the interrupt hierarchy. Only
the pinmux, the type specific parameters and register programming, the
population of the pads and the debug output differ.

The match data gives the number of GPIOs and of MPPs of the device: pin
i is a GPIO if i is less than the number of GPIOs and an MPP otherwise,
named gpio1..gpioN and mpp1..mppM as before. The pins of each type are
spaced by 0x100, starting at the base address of the device. The pinmux
functions are the GPIO ones, if the device has GPIOs, followed by the
MPP ones, if it has MPPs. The qcom,*-gpio and qcom,*-mpp devices are
matched by the same OF table, and the GPIO devices created by the PMIC
driver by the same platform ID table, each of them having pins of one
type only.

The pinctrl-spmi-mpp module disappears, the MPP compatibles now load
pinctrl-spmi-gpio, and the unused platform:qcom-spmi-mpp alias goes
away with it. The behaviour of the existing devices doesn't change,
except that an MPP configuration is only stored once it has been written
successfully, like for the GPIOs, and that MPP devices no longer
register a second, identical pin range when the DT already describes it
with gpio-ranges.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/pinctrl/qcom/Makefile            |    1 -
 drivers/pinctrl/qcom/pinctrl-spmi-gpio.c | 1214 +++++++++++++++++++++++-------
 drivers/pinctrl/qcom/pinctrl-spmi-mpp.c  | 1063 --------------------------
 3 files changed, 962 insertions(+), 1316 deletions(-)

diff --git a/drivers/pinctrl/qcom/Makefile b/drivers/pinctrl/qcom/Makefile
index 8ea242225d1f..9e9cbc952b82 100644
--- a/drivers/pinctrl/qcom/Makefile
+++ b/drivers/pinctrl/qcom/Makefile
@@ -46,7 +46,6 @@ obj-$(CONFIG_PINCTRL_MILOS_LPASS_LPI) += pinctrl-milos-lpass-lpi.o
 obj-$(CONFIG_PINCTRL_MOLOKAI)	+= pinctrl-molokai.o
 obj-$(CONFIG_PINCTRL_NORD)	+= pinctrl-nord.o
 obj-$(CONFIG_PINCTRL_QCOM_SPMI_PMIC) += pinctrl-spmi-gpio.o
-obj-$(CONFIG_PINCTRL_QCOM_SPMI_PMIC) += pinctrl-spmi-mpp.o
 obj-$(CONFIG_PINCTRL_QCOM_SSBI_PMIC) += pinctrl-ssbi-gpio.o
 obj-$(CONFIG_PINCTRL_QCOM_SSBI_PMIC) += pinctrl-ssbi-mpp.o
 obj-$(CONFIG_PINCTRL_QDU1000)	+= pinctrl-qdu1000.o
diff --git a/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c b/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
index b4ed6fe2232d..efac4ded3375 100644
--- a/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
+++ b/drivers/pinctrl/qcom/pinctrl-spmi-gpio.c
@@ -22,6 +22,7 @@
 #include <linux/pinctrl/pinmux.h>
 
 #include <dt-bindings/pinctrl/qcom,pmic-gpio.h>
+#include <dt-bindings/pinctrl/qcom,pmic-mpp.h>
 
 #include <soc/qcom/qcom-spmi-pmic.h>
 
@@ -116,6 +117,24 @@
 
 #define PMIC_GPIO_PHYSICAL_OFFSET		1
 
+/**
+ * struct pmic_pinctrl_data - pins of a device
+ * @ngpios: number of GPIOs, the first pins of the device
+ * @nmpps: number of MPPs, following the GPIOs
+ */
+struct pmic_pinctrl_data {
+	u8 ngpios;
+	u8 nmpps;
+};
+
+#define PMIC_GPIOS_MPPS(_ngpios, _nmpps)				\
+	(&(const struct pmic_pinctrl_data) {				\
+		.ngpios = (_ngpios),					\
+		.nmpps = (_nmpps),					\
+	})
+#define PMIC_GPIOS(_n)		PMIC_GPIOS_MPPS(_n, 0)
+#define PMIC_MPPS(_n)		PMIC_GPIOS_MPPS(0, _n)
+
 /* PMIC_GPIO_REG_LV_MV_ANA_PASS_THRU_SEL */
 #define PMIC_GPIO_LV_MV_ANA_MUX_SEL_MASK		0x3
 
@@ -140,43 +159,135 @@ enum pmic_gpio_func_index {
 	PMIC_GPIO_FUNC_INDEX_DTEST4,
 };
 
+#define PMIC_MPP_ADDRESS_RANGE			0x100
+
+/*
+ * Pull Up Values - it indicates whether a pull-up should be
+ * applied for bidirectional mode only. The hardware ignores the
+ * configuration when operating in other modes.
+ */
+#define PMIC_MPP_PULL_UP_0P6KOHM		0
+#define PMIC_MPP_PULL_UP_10KOHM			1
+#define PMIC_MPP_PULL_UP_30KOHM			2
+#define PMIC_MPP_PULL_UP_OPEN			3
+
+/* type registers base address bases */
+#define PMIC_MPP_REG_TYPE			0x4
+#define PMIC_MPP_REG_SUBTYPE			0x5
+
+/* mpp peripheral type and subtype values */
+#define PMIC_MPP_TYPE				0x11
+#define PMIC_MPP_SUBTYPE_4CH_NO_ANA_OUT		0x3
+#define PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT	0x4
+#define PMIC_MPP_SUBTYPE_4CH_NO_SINK		0x5
+#define PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK	0x6
+#define PMIC_MPP_SUBTYPE_4CH_FULL_FUNC		0x7
+#define PMIC_MPP_SUBTYPE_8CH_FULL_FUNC		0xf
+
+/* control register base address bases */
+#define PMIC_MPP_REG_MODE_CTL			0x40
+#define PMIC_MPP_REG_DIG_VIN_CTL		0x41
+#define PMIC_MPP_REG_DIG_PULL_CTL		0x42
+#define PMIC_MPP_REG_DIG_IN_CTL			0x43
+#define PMIC_MPP_REG_EN_CTL			0x46
+#define PMIC_MPP_REG_AOUT_CTL			0x48
+#define PMIC_MPP_REG_AIN_CTL			0x4a
+#define PMIC_MPP_REG_SINK_CTL			0x4c
+
+/* PMIC_MPP_REG_MODE_CTL */
+#define PMIC_MPP_REG_MODE_VALUE_MASK		0x1
+#define PMIC_MPP_REG_MODE_FUNCTION_SHIFT	1
+#define PMIC_MPP_REG_MODE_FUNCTION_MASK		0x7
+#define PMIC_MPP_REG_MODE_DIR_SHIFT		4
+#define PMIC_MPP_REG_MODE_DIR_MASK		0x7
+
+/* PMIC_MPP_REG_DIG_VIN_CTL */
+#define PMIC_MPP_REG_VIN_SHIFT			0
+#define PMIC_MPP_REG_VIN_MASK			0x7
+
+/* PMIC_MPP_REG_DIG_PULL_CTL */
+#define PMIC_MPP_REG_PULL_SHIFT			0
+#define PMIC_MPP_REG_PULL_MASK			0x7
+
+/* PMIC_MPP_REG_EN_CTL */
+#define PMIC_MPP_REG_MASTER_EN_SHIFT		7
+
+/* PMIC_MPP_REG_AIN_CTL */
+#define PMIC_MPP_REG_AIN_ROUTE_SHIFT		0
+#define PMIC_MPP_REG_AIN_ROUTE_MASK		0x7
+
+#define PMIC_MPP_MODE_DIGITAL_INPUT		0
+#define PMIC_MPP_MODE_DIGITAL_OUTPUT		1
+#define PMIC_MPP_MODE_DIGITAL_BIDIR		2
+#define PMIC_MPP_MODE_ANALOG_BIDIR		3
+#define PMIC_MPP_MODE_ANALOG_INPUT		4
+#define PMIC_MPP_MODE_ANALOG_OUTPUT		5
+#define PMIC_MPP_MODE_CURRENT_SINK		6
+
+#define PMIC_MPP_SELECTOR_NORMAL		0
+#define PMIC_MPP_SELECTOR_PAIRED		1
+#define PMIC_MPP_SELECTOR_DTEST_FIRST		4
+
+#define PMIC_MPP_PHYSICAL_OFFSET		1
+
+/* Qualcomm specific MPP pin configurations */
+#define PMIC_MPP_CONF_AMUX_ROUTE		(PIN_CONFIG_END + 1)
+#define PMIC_MPP_CONF_ANALOG_LEVEL		(PIN_CONFIG_END + 2)
+#define PMIC_MPP_CONF_DTEST_SELECTOR		(PIN_CONFIG_END + 3)
+#define PMIC_MPP_CONF_PAIRED			(PIN_CONFIG_END + 4)
+
 /**
- * struct pmic_gpio_pad - keep current GPIO settings
+ * struct pmic_gpio_pad - keep current GPIO or MPP settings
  * @base: Address base in SPMI device.
- * @is_enabled: Set to false when GPIO should be put in high Z state.
+ * @is_enabled: Set to false when the pin should be put in high Z state.
  * @out_value: Cached pin output value
- * @have_buffer: Set to true if GPIO output could be configured in push-pull,
- *	open-drain or open-source mode.
- * @output_enabled: Set to true if GPIO output logic is enabled.
- * @input_enabled: Set to true if GPIO input buffer logic is enabled.
- * @analog_pass: Set to true if GPIO is in analog-pass-through mode.
- * @lv_mv_type: Set to true if GPIO subtype is GPIO_LV(0x10) or GPIO_MV(0x11).
- * @num_sources: Number of power-sources supported by this GPIO.
+ * @output_enabled: Set to true if the output logic is enabled.
+ * @input_enabled: Set to true if the input buffer logic is enabled.
+ * @num_sources: Number of power-sources supported by this pin.
  * @power_source: Current power-source used.
- * @buffer_type: Push-pull, open-drain or open-source.
- * @pullup: Constant current which flow trough GPIO output buffer.
- * @strength: No, Low, Medium, High
- * @function: See pmic_gpio_functions[]
- * @atest: the ATEST selection for GPIO analog-pass-through mode
- * @dtest_buffer: the DTEST buffer selection for digital input mode.
+ * @pullup: GPIO: constant current which flow trough GPIO output buffer.
+ *	MPP: pullup resistor value, valid in bidirectional mode only.
+ * @function: See pmic_gpio_functions[] or pmic_mpp_functions[].
+ * @have_buffer: GPIO: set to true if the output could be configured in
+ *	push-pull, open-drain or open-source mode.
+ * @analog_pass: GPIO: set to true if in analog-pass-through mode.
+ * @lv_mv_type: GPIO: set to true if subtype is GPIO_LV(0x10) or GPIO_MV(0x11).
+ * @buffer_type: GPIO: push-pull, open-drain or open-source.
+ * @strength: GPIO: no, low, medium, high
+ * @atest: GPIO: the ATEST selection for analog-pass-through mode
+ * @dtest_buffer: GPIO: the DTEST buffer selection for digital input mode.
+ * @paired: MPP: pin operates in paired mode
+ * @has_pullup: MPP: pin has support to configure pullup
+ * @amux_input: MPP: set the source for analog input.
+ * @aout_level: MPP: analog output level
+ * @drive_strength: MPP: amount of current in sink mode
+ * @dtest: MPP: DTEST route selector
  */
 struct pmic_gpio_pad {
 	u16		base;
 	bool		is_enabled;
 	bool		out_value;
-	bool		have_buffer;
 	bool		output_enabled;
 	bool		input_enabled;
-	bool		analog_pass;
-	bool		lv_mv_type;
 	unsigned int	num_sources;
 	unsigned int	power_source;
-	unsigned int	buffer_type;
 	unsigned int	pullup;
-	unsigned int	strength;
 	unsigned int	function;
+
+	bool		have_buffer;
+	bool		analog_pass;
+	bool		lv_mv_type;
+	unsigned int	buffer_type;
+	unsigned int	strength;
 	unsigned int	atest;
 	unsigned int	dtest_buffer;
+
+	bool		paired;
+	bool		has_pullup;
+	unsigned int	amux_input;
+	unsigned int	aout_level;
+	unsigned int	drive_strength;
+	unsigned int	dtest;
 };
 
 struct pmic_gpio_state {
@@ -184,10 +295,17 @@ struct pmic_gpio_state {
 	struct regmap	*map;
 	struct pinctrl_dev *ctrl;
 	struct gpio_chip chip;
+	unsigned int	ngpios;
+	unsigned int	nmpps;
 	u8 usid;
-	u8 pid_base;
 };
 
+static bool pmic_pin_is_mpp(const struct pmic_gpio_state *state,
+			    unsigned int pin)
+{
+	return pin >= state->ngpios;
+}
+
 static const struct pinconf_generic_params pmic_gpio_bindings[] = {
 	{"qcom,pull-up-strength",	PMIC_GPIO_CONF_PULL_UP,		0},
 	{"qcom,drive-strength",		PMIC_GPIO_CONF_STRENGTH,	0},
@@ -227,6 +345,34 @@ static const char *const pmic_gpio_functions[] = {
 	[PMIC_GPIO_FUNC_INDEX_DTEST4]	= PMIC_GPIO_FUNC_DTEST4,
 };
 
+static const struct pinconf_generic_params pmic_mpp_bindings[] = {
+	{"qcom,amux-route",	PMIC_MPP_CONF_AMUX_ROUTE,	0},
+	{"qcom,analog-level",	PMIC_MPP_CONF_ANALOG_LEVEL,	0},
+	{"qcom,dtest",		PMIC_MPP_CONF_DTEST_SELECTOR,	0},
+	{"qcom,paired",		PMIC_MPP_CONF_PAIRED,		0},
+};
+
+#ifdef CONFIG_DEBUG_FS
+static const struct pin_config_item pmic_mpp_conf_items[] = {
+	PCONFDUMP(PMIC_MPP_CONF_AMUX_ROUTE, "analog mux", NULL, true),
+	PCONFDUMP(PMIC_MPP_CONF_ANALOG_LEVEL, "analog level", NULL, true),
+	PCONFDUMP(PMIC_MPP_CONF_DTEST_SELECTOR, "dtest", NULL, true),
+	PCONFDUMP(PMIC_MPP_CONF_PAIRED, "paired", NULL, false),
+};
+#endif
+
+static const char *const pmic_mpp_groups[] = {
+	"mpp1", "mpp2", "mpp3", "mpp4", "mpp5", "mpp6", "mpp7", "mpp8",
+};
+
+#define PMIC_MPP_DIGITAL	0
+#define PMIC_MPP_ANALOG		1
+#define PMIC_MPP_SINK		2
+
+static const char *const pmic_mpp_functions[] = {
+	"digital", "analog", "sink"
+};
+
 static int pmic_gpio_read(struct pmic_gpio_state *state,
 			  struct pmic_gpio_pad *pad, unsigned int addr)
 {
@@ -283,24 +429,46 @@ static const struct pinctrl_ops pmic_gpio_pinctrl_ops = {
 	.dt_free_map		= pinctrl_utils_free_map,
 };
 
-static int pmic_gpio_get_functions_count(struct pinctrl_dev *pctldev)
+static unsigned int pmic_gpio_num_functions(struct pmic_gpio_state *state)
+{
+	return state->ngpios ? ARRAY_SIZE(pmic_gpio_functions) : 0;
+}
+
+static int pmic_pin_get_functions_count(struct pinctrl_dev *pctldev)
 {
-	return ARRAY_SIZE(pmic_gpio_functions);
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+
+	return pmic_gpio_num_functions(state) +
+	       (state->nmpps ? ARRAY_SIZE(pmic_mpp_functions) : 0);
 }
 
-static const char *pmic_gpio_get_function_name(struct pinctrl_dev *pctldev,
-					       unsigned function)
+static const char *pmic_pin_get_function_name(struct pinctrl_dev *pctldev,
+					      unsigned int function)
 {
-	return pmic_gpio_functions[function];
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+	unsigned int ngpio_funcs = pmic_gpio_num_functions(state);
+
+	if (function < ngpio_funcs)
+		return pmic_gpio_functions[function];
+
+	return pmic_mpp_functions[function - ngpio_funcs];
 }
 
-static int pmic_gpio_get_function_groups(struct pinctrl_dev *pctldev,
-					 unsigned function,
-					 const char *const **groups,
-					 unsigned *const num_qgroups)
+static int pmic_pin_get_function_groups(struct pinctrl_dev *pctldev,
+					unsigned int function,
+					const char *const **groups,
+					unsigned int *const num_qgroups)
 {
-	*groups = pmic_gpio_groups;
-	*num_qgroups = pctldev->desc->npins;
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+
+	if (function < pmic_gpio_num_functions(state)) {
+		*groups = pmic_gpio_groups;
+		*num_qgroups = state->ngpios;
+	} else {
+		*groups = pmic_mpp_groups;
+		*num_qgroups = state->nmpps;
+	}
+
 	return 0;
 }
 
@@ -379,53 +547,223 @@ static int pmic_gpio_set_mux(struct pinctrl_dev *pctldev, unsigned function,
 	return pmic_gpio_write(state, pad, PMIC_GPIO_REG_EN_CTL, val);
 }
 
-static const struct pinmux_ops pmic_gpio_pinmux_ops = {
-	.get_functions_count	= pmic_gpio_get_functions_count,
-	.get_function_name	= pmic_gpio_get_function_name,
-	.get_function_groups	= pmic_gpio_get_function_groups,
-	.set_mux		= pmic_gpio_set_mux,
-};
+static int pmic_mpp_write_mode_ctl(struct pmic_gpio_state *state,
+				   struct pmic_gpio_pad *pad)
+{
+	unsigned int mode;
+	unsigned int sel;
+	unsigned int val;
+	unsigned int en;
+
+	switch (pad->function) {
+	case PMIC_MPP_ANALOG:
+		if (pad->input_enabled && pad->output_enabled)
+			mode = PMIC_MPP_MODE_ANALOG_BIDIR;
+		else if (pad->input_enabled)
+			mode = PMIC_MPP_MODE_ANALOG_INPUT;
+		else
+			mode = PMIC_MPP_MODE_ANALOG_OUTPUT;
+		break;
+	case PMIC_MPP_DIGITAL:
+		if (pad->input_enabled && pad->output_enabled)
+			mode = PMIC_MPP_MODE_DIGITAL_BIDIR;
+		else if (pad->input_enabled)
+			mode = PMIC_MPP_MODE_DIGITAL_INPUT;
+		else
+			mode = PMIC_MPP_MODE_DIGITAL_OUTPUT;
+		break;
+	case PMIC_MPP_SINK:
+	default:
+		mode = PMIC_MPP_MODE_CURRENT_SINK;
+		break;
+	}
 
-static int pmic_gpio_config_get(struct pinctrl_dev *pctldev,
-				unsigned int pin, unsigned long *config)
+	if (pad->dtest)
+		sel = PMIC_MPP_SELECTOR_DTEST_FIRST + pad->dtest - 1;
+	else if (pad->paired)
+		sel = PMIC_MPP_SELECTOR_PAIRED;
+	else
+		sel = PMIC_MPP_SELECTOR_NORMAL;
+
+	en = !!pad->out_value;
+
+	val = mode << PMIC_MPP_REG_MODE_DIR_SHIFT |
+	      sel << PMIC_MPP_REG_MODE_FUNCTION_SHIFT |
+	      en;
+
+	return pmic_gpio_write(state, pad, PMIC_MPP_REG_MODE_CTL, val);
+}
+
+static int pmic_mpp_set_mux(struct pinctrl_dev *pctldev, unsigned int function,
+			    unsigned int pin)
 {
-	unsigned param = pinconf_to_config_param(*config);
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
 	struct pmic_gpio_pad *pad;
-	unsigned arg;
+	unsigned int val;
+	int ret;
 
 	pad = pctldev->desc->pins[pin].drv_data;
 
+	pad->function = function;
+
+	ret = pmic_mpp_write_mode_ctl(state, pad);
+	if (ret < 0)
+		return ret;
+
+	val = pad->is_enabled << PMIC_MPP_REG_MASTER_EN_SHIFT;
+
+	return pmic_gpio_write(state, pad, PMIC_MPP_REG_EN_CTL, val);
+}
+
+static int pmic_pin_set_mux(struct pinctrl_dev *pctldev, unsigned int function,
+			    unsigned int pin)
+{
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+	unsigned int ngpio_funcs = pmic_gpio_num_functions(state);
+
+	if (pmic_pin_is_mpp(state, pin)) {
+		if (function < ngpio_funcs)
+			return -EINVAL;
+
+		return pmic_mpp_set_mux(pctldev, function - ngpio_funcs, pin);
+	}
+
+	return pmic_gpio_set_mux(pctldev, function, pin);
+}
+
+static const struct pinmux_ops pmic_gpio_pinmux_ops = {
+	.get_functions_count	= pmic_pin_get_functions_count,
+	.get_function_name	= pmic_pin_get_function_name,
+	.get_function_groups	= pmic_pin_get_function_groups,
+	.set_mux		= pmic_pin_set_mux,
+};
+
+static int pmic_gpio_get_param(struct pmic_gpio_pad *pad, unsigned int param,
+			       unsigned int *arg)
+{
 	switch (param) {
 	case PIN_CONFIG_DRIVE_PUSH_PULL:
 		if (pad->buffer_type != PMIC_GPIO_OUT_BUF_CMOS)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
 		break;
 	case PIN_CONFIG_DRIVE_OPEN_DRAIN:
 		if (pad->buffer_type != PMIC_GPIO_OUT_BUF_OPEN_DRAIN_NMOS)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
 		break;
 	case PIN_CONFIG_DRIVE_OPEN_SOURCE:
 		if (pad->buffer_type != PMIC_GPIO_OUT_BUF_OPEN_DRAIN_PMOS)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
 		break;
 	case PIN_CONFIG_BIAS_PULL_DOWN:
 		if (pad->pullup != PMIC_GPIO_PULL_DOWN)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
 		break;
 	case PIN_CONFIG_BIAS_DISABLE:
 		if (pad->pullup != PMIC_GPIO_PULL_DISABLE)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
 		break;
 	case PIN_CONFIG_BIAS_PULL_UP:
 		if (pad->pullup != PMIC_GPIO_PULL_UP_30)
 			return -EINVAL;
-		arg = 1;
+		*arg = 1;
+		break;
+	case PMIC_GPIO_CONF_PULL_UP:
+		*arg = pad->pullup;
+		break;
+	case PMIC_GPIO_CONF_STRENGTH:
+		switch (pad->strength) {
+		case PMIC_GPIO_OUT_STRENGTH_HIGH:
+			*arg = PMIC_GPIO_STRENGTH_HIGH;
+			break;
+		case PMIC_GPIO_OUT_STRENGTH_LOW:
+			*arg = PMIC_GPIO_STRENGTH_LOW;
+			break;
+		default:
+			*arg = pad->strength;
+			break;
+		}
+		break;
+	case PMIC_GPIO_CONF_ATEST:
+		*arg = pad->atest;
+		break;
+	case PMIC_GPIO_CONF_ANALOG_PASS:
+		*arg = pad->analog_pass;
+		break;
+	case PMIC_GPIO_CONF_DTEST_BUFFER:
+		*arg = pad->dtest_buffer;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	return 0;
+}
+
+static int pmic_mpp_get_param(struct pmic_gpio_pad *pad, unsigned int param,
+			      unsigned int *arg)
+{
+	switch (param) {
+	case PIN_CONFIG_BIAS_DISABLE:
+		if (pad->pullup != PMIC_MPP_PULL_UP_OPEN)
+			return -EINVAL;
+		*arg = 1;
 		break;
+	case PIN_CONFIG_BIAS_PULL_UP:
+		switch (pad->pullup) {
+		case PMIC_MPP_PULL_UP_0P6KOHM:
+			*arg = 600;
+			break;
+		case PMIC_MPP_PULL_UP_10KOHM:
+			*arg = 10000;
+			break;
+		case PMIC_MPP_PULL_UP_30KOHM:
+			*arg = 30000;
+			break;
+		default:
+			return -EINVAL;
+		}
+		break;
+	case PMIC_MPP_CONF_DTEST_SELECTOR:
+		*arg = pad->dtest;
+		break;
+	case PMIC_MPP_CONF_AMUX_ROUTE:
+		*arg = pad->amux_input;
+		break;
+	case PMIC_MPP_CONF_PAIRED:
+		if (!pad->paired)
+			return -EINVAL;
+		*arg = 1;
+		break;
+	case PIN_CONFIG_DRIVE_STRENGTH:
+		*arg = pad->drive_strength;
+		break;
+	case PMIC_MPP_CONF_ANALOG_LEVEL:
+		*arg = pad->aout_level;
+		break;
+	default:
+		return -EINVAL;
+	}
+
+	return 0;
+}
+
+static int pmic_gpio_config_get(struct pinctrl_dev *pctldev,
+				unsigned int pin, unsigned long *config)
+{
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+	unsigned int param = pinconf_to_config_param(*config);
+	struct pmic_gpio_pad *pad;
+	unsigned int arg;
+	int ret;
+
+	pad = pctldev->desc->pins[pin].drv_data;
+
+	switch (param) {
 	case PIN_CONFIG_BIAS_HIGH_IMPEDANCE:
 		if (pad->is_enabled)
 			return -EINVAL;
@@ -445,141 +783,143 @@ static int pmic_gpio_config_get(struct pinctrl_dev *pctldev,
 	case PIN_CONFIG_LEVEL:
 		arg = pad->out_value;
 		break;
+	default:
+		if (pmic_pin_is_mpp(state, pin))
+			ret = pmic_mpp_get_param(pad, param, &arg);
+		else
+			ret = pmic_gpio_get_param(pad, param, &arg);
+		if (ret < 0)
+			return ret;
+		break;
+	}
+
+	*config = pinconf_to_config_packed(param, arg);
+	return 0;
+}
+
+static int pmic_gpio_set_param(struct pmic_gpio_pad *pad, unsigned int param,
+			       unsigned int arg)
+{
+	switch (param) {
+	case PIN_CONFIG_DRIVE_PUSH_PULL:
+		pad->buffer_type = PMIC_GPIO_OUT_BUF_CMOS;
+		break;
+	case PIN_CONFIG_DRIVE_OPEN_DRAIN:
+		if (!pad->have_buffer)
+			return -EINVAL;
+		pad->buffer_type = PMIC_GPIO_OUT_BUF_OPEN_DRAIN_NMOS;
+		break;
+	case PIN_CONFIG_DRIVE_OPEN_SOURCE:
+		if (!pad->have_buffer)
+			return -EINVAL;
+		pad->buffer_type = PMIC_GPIO_OUT_BUF_OPEN_DRAIN_PMOS;
+		break;
+	case PIN_CONFIG_BIAS_DISABLE:
+		pad->pullup = PMIC_GPIO_PULL_DISABLE;
+		break;
+	case PIN_CONFIG_BIAS_PULL_UP:
+		pad->pullup = PMIC_GPIO_PULL_UP_30;
+		break;
+	case PIN_CONFIG_BIAS_PULL_DOWN:
+		if (arg)
+			pad->pullup = PMIC_GPIO_PULL_DOWN;
+		else
+			pad->pullup = PMIC_GPIO_PULL_DISABLE;
+		break;
 	case PMIC_GPIO_CONF_PULL_UP:
-		arg = pad->pullup;
+		if (arg > PMIC_GPIO_PULL_UP_1P5_30)
+			return -EINVAL;
+		pad->pullup = arg;
 		break;
 	case PMIC_GPIO_CONF_STRENGTH:
-		switch (pad->strength) {
-		case PMIC_GPIO_OUT_STRENGTH_HIGH:
-			arg = PMIC_GPIO_STRENGTH_HIGH;
+		if (arg > PMIC_GPIO_STRENGTH_LOW)
+			return -EINVAL;
+		switch (arg) {
+		case PMIC_GPIO_STRENGTH_HIGH:
+			pad->strength = PMIC_GPIO_OUT_STRENGTH_HIGH;
 			break;
-		case PMIC_GPIO_OUT_STRENGTH_LOW:
-			arg = PMIC_GPIO_STRENGTH_LOW;
+		case PMIC_GPIO_STRENGTH_LOW:
+			pad->strength = PMIC_GPIO_OUT_STRENGTH_LOW;
 			break;
 		default:
-			arg = pad->strength;
+			pad->strength = arg;
 			break;
 		}
 		break;
 	case PMIC_GPIO_CONF_ATEST:
-		arg = pad->atest;
+		if (!pad->lv_mv_type || arg > 4)
+			return -EINVAL;
+		pad->atest = arg;
 		break;
 	case PMIC_GPIO_CONF_ANALOG_PASS:
-		arg = pad->analog_pass;
+		if (!pad->lv_mv_type)
+			return -EINVAL;
+		pad->analog_pass = true;
 		break;
 	case PMIC_GPIO_CONF_DTEST_BUFFER:
-		arg = pad->dtest_buffer;
+		if (arg > 4)
+			return -EINVAL;
+		pad->dtest_buffer = arg;
 		break;
 	default:
 		return -EINVAL;
 	}
 
-	*config = pinconf_to_config_packed(param, arg);
 	return 0;
 }
 
-static int pmic_gpio_config_set(struct pinctrl_dev *pctldev, unsigned int pin,
-				unsigned long *configs, unsigned nconfs)
+static int pmic_mpp_set_param(struct pmic_gpio_pad *pad, unsigned int param,
+			      unsigned int arg)
 {
-	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
-	struct pmic_gpio_pad *old, *pad, cpy;
-	unsigned param, arg;
-	unsigned int val;
-	int i, ret;
-
-	old = pctldev->desc->pins[pin].drv_data;
-	cpy = *old;
-	pad = &cpy;
-
-	pad->is_enabled = true;
-	for (i = 0; i < nconfs; i++) {
-		param = pinconf_to_config_param(configs[i]);
-		arg = pinconf_to_config_argument(configs[i]);
-
-		switch (param) {
-		case PIN_CONFIG_DRIVE_PUSH_PULL:
-			pad->buffer_type = PMIC_GPIO_OUT_BUF_CMOS;
-			break;
-		case PIN_CONFIG_DRIVE_OPEN_DRAIN:
-			if (!pad->have_buffer)
-				return -EINVAL;
-			pad->buffer_type = PMIC_GPIO_OUT_BUF_OPEN_DRAIN_NMOS;
-			break;
-		case PIN_CONFIG_DRIVE_OPEN_SOURCE:
-			if (!pad->have_buffer)
-				return -EINVAL;
-			pad->buffer_type = PMIC_GPIO_OUT_BUF_OPEN_DRAIN_PMOS;
-			break;
-		case PIN_CONFIG_BIAS_DISABLE:
-			pad->pullup = PMIC_GPIO_PULL_DISABLE;
-			break;
-		case PIN_CONFIG_BIAS_PULL_UP:
-			pad->pullup = PMIC_GPIO_PULL_UP_30;
-			break;
-		case PIN_CONFIG_BIAS_PULL_DOWN:
-			if (arg)
-				pad->pullup = PMIC_GPIO_PULL_DOWN;
-			else
-				pad->pullup = PMIC_GPIO_PULL_DISABLE;
-			break;
-		case PIN_CONFIG_BIAS_HIGH_IMPEDANCE:
-			pad->is_enabled = false;
-			break;
-		case PIN_CONFIG_POWER_SOURCE:
-			if (arg >= pad->num_sources)
-				return -EINVAL;
-			pad->power_source = arg;
-			break;
-		case PIN_CONFIG_INPUT_ENABLE:
-			pad->input_enabled = arg ? true : false;
-			break;
-		case PIN_CONFIG_OUTPUT_ENABLE:
-			pad->output_enabled = arg ? true : false;
-			break;
-		case PIN_CONFIG_LEVEL:
-			pad->output_enabled = true;
-			pad->out_value = arg;
-			break;
-		case PMIC_GPIO_CONF_PULL_UP:
-			if (arg > PMIC_GPIO_PULL_UP_1P5_30)
-				return -EINVAL;
-			pad->pullup = arg;
-			break;
-		case PMIC_GPIO_CONF_STRENGTH:
-			if (arg > PMIC_GPIO_STRENGTH_LOW)
-				return -EINVAL;
-			switch (arg) {
-			case PMIC_GPIO_STRENGTH_HIGH:
-				pad->strength = PMIC_GPIO_OUT_STRENGTH_HIGH;
-				break;
-			case PMIC_GPIO_STRENGTH_LOW:
-				pad->strength = PMIC_GPIO_OUT_STRENGTH_LOW;
-				break;
-			default:
-				pad->strength = arg;
-				break;
-			}
-			break;
-		case PMIC_GPIO_CONF_ATEST:
-			if (!pad->lv_mv_type || arg > 4)
-				return -EINVAL;
-			pad->atest = arg;
+	switch (param) {
+	case PIN_CONFIG_BIAS_DISABLE:
+		pad->pullup = PMIC_MPP_PULL_UP_OPEN;
+		break;
+	case PIN_CONFIG_BIAS_PULL_UP:
+		switch (arg) {
+		case 600:
+			pad->pullup = PMIC_MPP_PULL_UP_0P6KOHM;
 			break;
-		case PMIC_GPIO_CONF_ANALOG_PASS:
-			if (!pad->lv_mv_type)
-				return -EINVAL;
-			pad->analog_pass = true;
+		case 10000:
+			pad->pullup = PMIC_MPP_PULL_UP_10KOHM;
 			break;
-		case PMIC_GPIO_CONF_DTEST_BUFFER:
-			if (arg > 4)
-				return -EINVAL;
-			pad->dtest_buffer = arg;
+		case 30000:
+			pad->pullup = PMIC_MPP_PULL_UP_30KOHM;
 			break;
 		default:
 			return -EINVAL;
 		}
+		break;
+	case PMIC_MPP_CONF_DTEST_SELECTOR:
+		pad->dtest = arg;
+		break;
+	case PIN_CONFIG_DRIVE_STRENGTH:
+		pad->drive_strength = arg;
+		break;
+	case PMIC_MPP_CONF_AMUX_ROUTE:
+		if (arg >= PMIC_MPP_AMUX_ROUTE_ABUS4)
+			return -EINVAL;
+		pad->amux_input = arg;
+		break;
+	case PMIC_MPP_CONF_ANALOG_LEVEL:
+		pad->aout_level = arg;
+		break;
+	case PMIC_MPP_CONF_PAIRED:
+		pad->paired = !!arg;
+		break;
+	default:
+		return -EINVAL;
 	}
 
+	return 0;
+}
+
+static int pmic_gpio_write_config(struct pmic_gpio_state *state,
+				  struct pmic_gpio_pad *pad)
+{
+	unsigned int val;
+	int ret;
+
 	val = pad->power_source << PMIC_GPIO_REG_VIN_SHIFT;
 
 	ret = pmic_gpio_write(state, pad, PMIC_GPIO_REG_DIG_VIN_CTL, val);
@@ -654,7 +994,104 @@ static int pmic_gpio_config_set(struct pinctrl_dev *pctldev, unsigned int pin,
 
 	val = pad->is_enabled << PMIC_GPIO_REG_MASTER_EN_SHIFT;
 
-	ret = pmic_gpio_write(state, pad, PMIC_GPIO_REG_EN_CTL, val);
+	return pmic_gpio_write(state, pad, PMIC_GPIO_REG_EN_CTL, val);
+}
+
+static int pmic_mpp_write_config(struct pmic_gpio_state *state,
+				 struct pmic_gpio_pad *pad)
+{
+	unsigned int val;
+	int ret;
+
+	val = pad->power_source << PMIC_MPP_REG_VIN_SHIFT;
+
+	ret = pmic_gpio_write(state, pad, PMIC_MPP_REG_DIG_VIN_CTL, val);
+	if (ret < 0)
+		return ret;
+
+	if (pad->has_pullup) {
+		val = pad->pullup << PMIC_MPP_REG_PULL_SHIFT;
+
+		ret = pmic_gpio_write(state, pad, PMIC_MPP_REG_DIG_PULL_CTL,
+				      val);
+		if (ret < 0)
+			return ret;
+	}
+
+	val = pad->amux_input & PMIC_MPP_REG_AIN_ROUTE_MASK;
+
+	ret = pmic_gpio_write(state, pad, PMIC_MPP_REG_AIN_CTL, val);
+	if (ret < 0)
+		return ret;
+
+	ret = pmic_gpio_write(state, pad, PMIC_MPP_REG_AOUT_CTL, pad->aout_level);
+	if (ret < 0)
+		return ret;
+
+	ret = pmic_mpp_write_mode_ctl(state, pad);
+	if (ret < 0)
+		return ret;
+
+	ret = pmic_gpio_write(state, pad, PMIC_MPP_REG_SINK_CTL, pad->drive_strength);
+	if (ret < 0)
+		return ret;
+
+	val = pad->is_enabled << PMIC_MPP_REG_MASTER_EN_SHIFT;
+
+	return pmic_gpio_write(state, pad, PMIC_MPP_REG_EN_CTL, val);
+}
+
+static int pmic_gpio_config_set(struct pinctrl_dev *pctldev, unsigned int pin,
+				unsigned long *configs, unsigned int nconfs)
+{
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+	struct pmic_gpio_pad *old, *pad, cpy;
+	unsigned int param, arg;
+	int i, ret;
+
+	old = pctldev->desc->pins[pin].drv_data;
+	cpy = *old;
+	pad = &cpy;
+
+	pad->is_enabled = true;
+	for (i = 0; i < nconfs; i++) {
+		param = pinconf_to_config_param(configs[i]);
+		arg = pinconf_to_config_argument(configs[i]);
+
+		switch (param) {
+		case PIN_CONFIG_BIAS_HIGH_IMPEDANCE:
+			pad->is_enabled = false;
+			break;
+		case PIN_CONFIG_POWER_SOURCE:
+			if (arg >= pad->num_sources)
+				return -EINVAL;
+			pad->power_source = arg;
+			break;
+		case PIN_CONFIG_INPUT_ENABLE:
+			pad->input_enabled = arg ? true : false;
+			break;
+		case PIN_CONFIG_OUTPUT_ENABLE:
+			pad->output_enabled = arg ? true : false;
+			break;
+		case PIN_CONFIG_LEVEL:
+			pad->output_enabled = true;
+			pad->out_value = arg;
+			break;
+		default:
+			if (pmic_pin_is_mpp(state, pin))
+				ret = pmic_mpp_set_param(pad, param, arg);
+			else
+				ret = pmic_gpio_set_param(pad, param, arg);
+			if (ret < 0)
+				return ret;
+			break;
+		}
+	}
+
+	if (pmic_pin_is_mpp(state, pin))
+		ret = pmic_mpp_write_config(state, pad);
+	else
+		ret = pmic_gpio_write_config(state, pad);
 	if (ret < 0)
 		return ret;
 
@@ -723,11 +1160,63 @@ static void pmic_gpio_config_dbg_show(struct pinctrl_dev *pctldev,
 	}
 }
 
+static void pmic_mpp_config_dbg_show(struct pinctrl_dev *pctldev,
+				     struct seq_file *s, unsigned int pin)
+{
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+	struct pmic_gpio_pad *pad;
+	int ret;
+
+	static const char *const biases[] = {
+		"0.6kOhm", "10kOhm", "30kOhm", "Disabled"
+	};
+
+	pad = pctldev->desc->pins[pin].drv_data;
+
+	seq_printf(s, " mpp%-2d:", pin - state->ngpios + PMIC_MPP_PHYSICAL_OFFSET);
+
+	if (!pad->is_enabled) {
+		seq_puts(s, " ---");
+	} else {
+		if (pad->input_enabled) {
+			ret = pmic_gpio_read(state, pad, PMIC_MPP_REG_RT_STS);
+			if (ret < 0)
+				return;
+
+			ret &= PMIC_MPP_REG_RT_STS_VAL_MASK;
+			pad->out_value = ret;
+		}
+
+		seq_printf(s, " %-4s", pad->output_enabled ? "out" : "in");
+		seq_printf(s, " %-7s", pmic_mpp_functions[pad->function]);
+		seq_printf(s, " vin-%d", pad->power_source);
+		seq_printf(s, " %d", pad->aout_level);
+		if (pad->has_pullup)
+			seq_printf(s, " %-8s", biases[pad->pullup]);
+		seq_printf(s, " %-4s", str_high_low(pad->out_value));
+		if (pad->dtest)
+			seq_printf(s, " dtest%d", pad->dtest);
+		if (pad->paired)
+			seq_puts(s, " paired");
+	}
+}
+
+static void pmic_pin_config_dbg_show(struct pinctrl_dev *pctldev,
+				     struct seq_file *s, unsigned int pin)
+{
+	struct pmic_gpio_state *state = pinctrl_dev_get_drvdata(pctldev);
+
+	if (pmic_pin_is_mpp(state, pin))
+		pmic_mpp_config_dbg_show(pctldev, s, pin);
+	else
+		pmic_gpio_config_dbg_show(pctldev, s, pin);
+}
+
 static const struct pinconf_ops pmic_gpio_pinconf_ops = {
 	.is_generic			= true,
 	.pin_config_group_get		= pmic_gpio_config_get,
 	.pin_config_group_set		= pmic_gpio_config_set,
-	.pin_config_group_dbg_show	= pmic_gpio_config_dbg_show,
+	.pin_config_group_dbg_show	= pmic_pin_config_dbg_show,
 };
 
 static int pmic_gpio_get_direction(struct gpio_chip *chip, unsigned pin)
@@ -737,6 +1226,9 @@ static int pmic_gpio_get_direction(struct gpio_chip *chip, unsigned pin)
 
 	pad = state->ctrl->desc->pins[pin].drv_data;
 
+	if (pmic_pin_is_mpp(state, pin) && pad->function != PMIC_MPP_DIGITAL)
+		return -EINVAL;
+
 	if (!pad->is_enabled || pad->analog_pass ||
 	    (!pad->input_enabled && !pad->output_enabled))
 		return -EINVAL;
@@ -780,6 +1272,7 @@ static int pmic_gpio_direction_output(struct gpio_chip *chip,
 	 * already up to date here.
 	 */
 	configs[0] = pinconf_to_config_packed(PIN_CONFIG_INPUT_ENABLE,
+					     !pmic_pin_is_mpp(state, pin) &&
 					     pad->buffer_type != PMIC_GPIO_OUT_BUF_CMOS);
 	configs[1] = pinconf_to_config_packed(PIN_CONFIG_LEVEL, val);
 
@@ -838,7 +1331,7 @@ static void pmic_gpio_dbg_show(struct seq_file *s, struct gpio_chip *chip)
 	unsigned i;
 
 	for (i = 0; i < chip->ngpio; i++) {
-		pmic_gpio_config_dbg_show(state->ctrl, s, i);
+		pmic_pin_config_dbg_show(state->ctrl, s, i);
 		seq_puts(s, "\n");
 	}
 }
@@ -1013,6 +1506,194 @@ static int pmic_gpio_populate(struct pmic_gpio_state *state,
 	return 0;
 }
 
+static int pmic_mpp_populate(struct pmic_gpio_state *state,
+			     struct pmic_gpio_pad *pad)
+{
+	int type, subtype, val, dir;
+	unsigned int sel;
+
+	type = pmic_gpio_read(state, pad, PMIC_MPP_REG_TYPE);
+	if (type < 0)
+		return type;
+
+	if (type != PMIC_MPP_TYPE) {
+		dev_err(state->dev, "incorrect block type 0x%x at 0x%x\n",
+			type, pad->base);
+		return -ENODEV;
+	}
+
+	subtype = pmic_gpio_read(state, pad, PMIC_MPP_REG_SUBTYPE);
+	if (subtype < 0)
+		return subtype;
+
+	switch (subtype) {
+	case PMIC_MPP_SUBTYPE_4CH_NO_ANA_OUT:
+	case PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT:
+	case PMIC_MPP_SUBTYPE_4CH_NO_SINK:
+	case PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK:
+	case PMIC_MPP_SUBTYPE_4CH_FULL_FUNC:
+		pad->num_sources = 4;
+		break;
+	case PMIC_MPP_SUBTYPE_8CH_FULL_FUNC:
+		pad->num_sources = 8;
+		break;
+	default:
+		dev_err(state->dev, "unknown MPP type 0x%x at 0x%x\n",
+			subtype, pad->base);
+		return -ENODEV;
+	}
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_MODE_CTL);
+	if (val < 0)
+		return val;
+
+	pad->out_value = val & PMIC_MPP_REG_MODE_VALUE_MASK;
+
+	dir = val >> PMIC_MPP_REG_MODE_DIR_SHIFT;
+	dir &= PMIC_MPP_REG_MODE_DIR_MASK;
+
+	switch (dir) {
+	case PMIC_MPP_MODE_DIGITAL_INPUT:
+		pad->input_enabled = true;
+		pad->output_enabled = false;
+		pad->function = PMIC_MPP_DIGITAL;
+		break;
+	case PMIC_MPP_MODE_DIGITAL_OUTPUT:
+		pad->input_enabled = false;
+		pad->output_enabled = true;
+		pad->function = PMIC_MPP_DIGITAL;
+		break;
+	case PMIC_MPP_MODE_DIGITAL_BIDIR:
+		pad->input_enabled = true;
+		pad->output_enabled = true;
+		pad->function = PMIC_MPP_DIGITAL;
+		break;
+	case PMIC_MPP_MODE_ANALOG_BIDIR:
+		pad->input_enabled = true;
+		pad->output_enabled = true;
+		pad->function = PMIC_MPP_ANALOG;
+		break;
+	case PMIC_MPP_MODE_ANALOG_INPUT:
+		pad->input_enabled = true;
+		pad->output_enabled = false;
+		pad->function = PMIC_MPP_ANALOG;
+		break;
+	case PMIC_MPP_MODE_ANALOG_OUTPUT:
+		pad->input_enabled = false;
+		pad->output_enabled = true;
+		pad->function = PMIC_MPP_ANALOG;
+		break;
+	case PMIC_MPP_MODE_CURRENT_SINK:
+		pad->input_enabled = false;
+		pad->output_enabled = true;
+		pad->function = PMIC_MPP_SINK;
+		break;
+	default:
+		dev_err(state->dev, "unknown MPP direction\n");
+		return -ENODEV;
+	}
+
+	sel = val >> PMIC_MPP_REG_MODE_FUNCTION_SHIFT;
+	sel &= PMIC_MPP_REG_MODE_FUNCTION_MASK;
+
+	if (sel >= PMIC_MPP_SELECTOR_DTEST_FIRST)
+		pad->dtest = sel + 1;
+	else if (sel == PMIC_MPP_SELECTOR_PAIRED)
+		pad->paired = true;
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_DIG_VIN_CTL);
+	if (val < 0)
+		return val;
+
+	pad->power_source = val >> PMIC_MPP_REG_VIN_SHIFT;
+	pad->power_source &= PMIC_MPP_REG_VIN_MASK;
+
+	if (subtype != PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT &&
+	    subtype != PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK) {
+		val = pmic_gpio_read(state, pad, PMIC_MPP_REG_DIG_PULL_CTL);
+		if (val < 0)
+			return val;
+
+		pad->pullup = val >> PMIC_MPP_REG_PULL_SHIFT;
+		pad->pullup &= PMIC_MPP_REG_PULL_MASK;
+		pad->has_pullup = true;
+	}
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_AIN_CTL);
+	if (val < 0)
+		return val;
+
+	pad->amux_input = val >> PMIC_MPP_REG_AIN_ROUTE_SHIFT;
+	pad->amux_input &= PMIC_MPP_REG_AIN_ROUTE_MASK;
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_SINK_CTL);
+	if (val < 0)
+		return val;
+
+	pad->drive_strength = val;
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_AOUT_CTL);
+	if (val < 0)
+		return val;
+
+	pad->aout_level = val;
+
+	val = pmic_gpio_read(state, pad, PMIC_MPP_REG_EN_CTL);
+	if (val < 0)
+		return val;
+
+	pad->is_enabled = !!val;
+
+	return 0;
+}
+
+static int pmic_gpio_add_pins(struct pmic_gpio_state *state, u32 base,
+			      struct pinctrl_pin_desc *pindesc,
+			      struct pmic_gpio_pad *pads)
+{
+	unsigned int i;
+	int ret;
+
+	for (i = 0; i < state->ngpios; i++) {
+		pindesc[i].drv_data = &pads[i];
+		pindesc[i].number = i;
+		pindesc[i].name = pmic_gpio_groups[i];
+
+		pads[i].base = base + i * PMIC_GPIO_ADDRESS_RANGE;
+
+		ret = pmic_gpio_populate(state, &pads[i]);
+		if (ret < 0)
+			return ret;
+	}
+
+	return 0;
+}
+
+static int pmic_mpp_add_pins(struct pmic_gpio_state *state, u32 base,
+			     struct pinctrl_pin_desc *pindesc,
+			     struct pmic_gpio_pad *pads)
+{
+	unsigned int i;
+	int ret;
+
+	if (state->nmpps > ARRAY_SIZE(pmic_mpp_groups))
+		return -EINVAL;
+
+	for (i = 0; i < state->nmpps; i++) {
+		pindesc[i].drv_data = &pads[i];
+		pindesc[i].number = state->ngpios + i;
+		pindesc[i].name = pmic_mpp_groups[i];
+
+		pads[i].base = base + i * PMIC_MPP_ADDRESS_RANGE;
+
+		ret = pmic_mpp_populate(state, &pads[i]);
+		if (ret < 0)
+			return ret;
+	}
+
+	return 0;
+}
+
 static int pmic_gpio_domain_translate(struct irq_domain *domain,
 				      struct irq_fwspec *fwspec,
 				      unsigned long *hwirq,
@@ -1045,8 +1726,9 @@ static int pmic_gpio_child_to_parent_hwirq(struct gpio_chip *chip,
 					   unsigned int *parent_type)
 {
 	struct pmic_gpio_state *state = gpiochip_get_data(chip);
+	struct pmic_gpio_pad *pad = state->ctrl->desc->pins[child_hwirq].drv_data;
 
-	*parent_hwirq = child_hwirq + state->pid_base;
+	*parent_hwirq = pad->base >> 8;
 	*parent_type = child_type;
 
 	return 0;
@@ -1098,6 +1780,17 @@ static const struct irq_chip spmi_gpio_irq_chip = {
 	GPIOCHIP_IRQ_RESOURCE_HELPERS,
 };
 
+static const struct irq_chip spmi_mpp_irq_chip = {
+	.name		= "spmi-mpp",
+	.irq_ack	= irq_chip_ack_parent,
+	.irq_mask	= pmic_gpio_irq_mask,
+	.irq_unmask	= pmic_gpio_irq_unmask,
+	.irq_set_type	= irq_chip_set_type_parent,
+	.irq_set_wake	= irq_chip_set_wake_parent,
+	.flags		= IRQCHIP_IMMUTABLE | IRQCHIP_MASK_ON_SUSPEND,
+	GPIOCHIP_IRQ_RESOURCE_HELPERS,
+};
+
 static int pmic_gpio_probe(struct platform_device *pdev)
 {
 	struct irq_domain *parent_domain;
@@ -1105,11 +1798,12 @@ static int pmic_gpio_probe(struct platform_device *pdev)
 	struct device *dev = &pdev->dev;
 	struct pinctrl_pin_desc *pindesc;
 	struct pinctrl_desc *pctrldesc;
-	struct pmic_gpio_pad *pad, *pads;
+	struct pmic_gpio_pad *pads;
 	struct pmic_gpio_state *state;
 	struct gpio_irq_chip *girq;
 	const struct spmi_device *parent_spmi_dev;
-	int ret, npins, i;
+	const struct pmic_pinctrl_data *data;
+	int ret, npins;
 	u32 reg;
 
 	ret = qcom_pmic_get_base(pdev, 0, &reg);
@@ -1118,19 +1812,24 @@ static int pmic_gpio_probe(struct platform_device *pdev)
 		return ret;
 	}
 
-	npins = (uintptr_t)platform_get_match_data(pdev);
+	data = platform_get_match_data(pdev);
+	if (!data)
+		return -ENODEV;
 
 	state = devm_kzalloc_obj(dev, *state);
 	if (!state)
 		return -ENOMEM;
 
+	state->ngpios = data->ngpios;
+	state->nmpps = data->nmpps;
+	npins = state->ngpios + state->nmpps;
+
 	platform_set_drvdata(pdev, state);
 
 	state->dev = &pdev->dev;
 	state->map = dev_get_regmap(dev->parent, NULL);
 	parent_spmi_dev = to_spmi_device(dev->parent);
 	state->usid = parent_spmi_dev->usid;
-	state->pid_base = reg >> 8;
 
 	pindesc = devm_kzalloc_objs(dev, *pindesc, npins);
 	if (!pindesc)
@@ -1151,24 +1850,23 @@ static int pmic_gpio_probe(struct platform_device *pdev)
 	pctrldesc->name = dev_name(dev);
 	pctrldesc->pins = pindesc;
 	pctrldesc->npins = npins;
-	pctrldesc->num_custom_params = ARRAY_SIZE(pmic_gpio_bindings);
-	pctrldesc->custom_params = pmic_gpio_bindings;
+	if (state->ngpios) {
+		pctrldesc->num_custom_params = ARRAY_SIZE(pmic_gpio_bindings);
+		pctrldesc->custom_params = pmic_gpio_bindings;
 #ifdef CONFIG_DEBUG_FS
-	pctrldesc->custom_conf_items = pmic_conf_items;
+		pctrldesc->custom_conf_items = pmic_conf_items;
 #endif
-
-	for (i = 0; i < npins; i++, pindesc++) {
-		pad = &pads[i];
-		pindesc->drv_data = pad;
-		pindesc->number = i;
-		pindesc->name = pmic_gpio_groups[i];
-
-		pad->base = reg + i * PMIC_GPIO_ADDRESS_RANGE;
-
-		ret = pmic_gpio_populate(state, pad);
-		if (ret < 0)
-			return ret;
+		ret = pmic_gpio_add_pins(state, reg, pindesc, pads);
+	} else {
+		pctrldesc->num_custom_params = ARRAY_SIZE(pmic_mpp_bindings);
+		pctrldesc->custom_params = pmic_mpp_bindings;
+#ifdef CONFIG_DEBUG_FS
+		pctrldesc->custom_conf_items = pmic_mpp_conf_items;
+#endif
+		ret = pmic_mpp_add_pins(state, reg, pindesc, pads);
 	}
+	if (ret < 0)
+		return ret;
 
 	state->chip = pmic_gpio_gpio_template;
 	state->chip.parent = dev;
@@ -1192,7 +1890,8 @@ static int pmic_gpio_probe(struct platform_device *pdev)
 		return -ENXIO;
 
 	girq = &state->chip.irq;
-	gpio_irq_chip_set_chip(girq, &spmi_gpio_irq_chip);
+	gpio_irq_chip_set_chip(girq, state->ngpios ? &spmi_gpio_irq_chip :
+						     &spmi_mpp_irq_chip);
 	girq->default_type = IRQ_TYPE_NONE;
 	girq->handler = handle_level_irq;
 	girq->fwnode = dev_fwnode(state->dev);
@@ -1242,98 +1941,109 @@ static void pmic_gpio_remove(struct platform_device *pdev)
 }
 
 static const struct of_device_id pmic_gpio_of_match[] = {
-	{ .compatible = "qcom,pm2250-gpio", .data = (void *) 10 },
+	{ .compatible = "qcom,pm2250-gpio", .data = PMIC_GPIOS(10) },
 	/* pm660 has 13 GPIOs with holes on 1, 5, 6, 7, 8 and 10 */
-	{ .compatible = "qcom,pm660-gpio", .data = (void *) 13 },
+	{ .compatible = "qcom,pm660-gpio", .data = PMIC_GPIOS(13) },
 	/* pm660l has 12 GPIOs with holes on 1, 2, 10, 11 and 12 */
-	{ .compatible = "qcom,pm660l-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm6125-gpio", .data = (void *) 9 },
-	{ .compatible = "qcom,pm6150-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pm6150l-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm6350-gpio", .data = (void *) 9 },
-	{ .compatible = "qcom,pm6450-gpio", .data = (void *) 9 },
-	{ .compatible = "qcom,pm7250b-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm7325-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pm7550-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm7550ba-gpio", .data = (void *) 8},
-	{ .compatible = "qcom,pm8005-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8010-gpio", .data = (void *) 2 },
-	{ .compatible = "qcom,pm8019-gpio", .data = (void *) 6 },
+	{ .compatible = "qcom,pm660l-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm6125-gpio", .data = PMIC_GPIOS(9) },
+	{ .compatible = "qcom,pm6150-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pm6150l-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm6350-gpio", .data = PMIC_GPIOS(9) },
+	{ .compatible = "qcom,pm6450-gpio", .data = PMIC_GPIOS(9) },
+	{ .compatible = "qcom,pm7250b-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm7325-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pm7550-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm7550ba-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8005-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pm8010-gpio", .data = PMIC_GPIOS(2) },
+	{ .compatible = "qcom,pm8019-gpio", .data = PMIC_GPIOS(6) },
+	{ .compatible = "qcom,pm8019-mpp", .data = PMIC_MPPS(6) },
 	/* pm8150 has 10 GPIOs with holes on 2, 5, 7 and 8 */
-	{ .compatible = "qcom,pm8150-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pmc8180-gpio", .data = (void *) 10 },
+	{ .compatible = "qcom,pm8150-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pmc8180-gpio", .data = PMIC_GPIOS(10) },
 	/* pm8150b has 12 GPIOs with holes on 3, r and 7 */
-	{ .compatible = "qcom,pm8150b-gpio", .data = (void *) 12 },
+	{ .compatible = "qcom,pm8150b-gpio", .data = PMIC_GPIOS(12) },
 	/* pm8150l has 12 GPIOs with holes on 7 */
-	{ .compatible = "qcom,pm8150l-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pmc8180c-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm8226-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8350-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pm8350b-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8350c-gpio", .data = (void *) 9 },
-	{ .compatible = "qcom,pm8450-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8550-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm8550b-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pm8550ve-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8550vs-gpio", .data = (void *) 6 },
-	{ .compatible = "qcom,pm8916-gpio", .data = (void *) 4 },
+	{ .compatible = "qcom,pm8150l-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pmc8180c-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm8226-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8226-mpp", .data = PMIC_MPPS(8) },
+	{ .compatible = "qcom,pm8350-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pm8350b-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8350c-gpio", .data = PMIC_GPIOS(9) },
+	{ .compatible = "qcom,pm8450-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pm8550-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm8550b-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pm8550ve-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8550vs-gpio", .data = PMIC_GPIOS(6) },
+	{ .compatible = "qcom,pm8841-mpp", .data = PMIC_MPPS(4) },
+	{ .compatible = "qcom,pm8916-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pm8916-mpp", .data = PMIC_MPPS(4) },
 	/* pm8937 has 8 GPIOs with holes on 3, 4 and 6 */
-	{ .compatible = "qcom,pm8937-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8941-gpio", .data = (void *) 36 },
+	{ .compatible = "qcom,pm8937-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8937-mpp", .data = PMIC_MPPS(4) },
+	{ .compatible = "qcom,pm8941-gpio", .data = PMIC_GPIOS(36) },
+	{ .compatible = "qcom,pm8941-mpp", .data = PMIC_MPPS(8) },
 	/* pm8950 has 8 GPIOs with holes on 3 */
-	{ .compatible = "qcom,pm8950-gpio", .data = (void *) 8 },
+	{ .compatible = "qcom,pm8950-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8950-mpp", .data = PMIC_MPPS(4) },
 	/* pm8953 has 8 GPIOs with holes on 3 and 6 */
-	{ .compatible = "qcom,pm8953-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8994-gpio", .data = (void *) 22 },
-	{ .compatible = "qcom,pm8998-gpio", .data = (void *) 26 },
-	{ .compatible = "qcom,pma8084-gpio", .data = (void *) 22 },
-	{ .compatible = "qcom,pmau0102-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pmc8380-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pmcx0102-gpio", .data = (void *)14 },
-	{ .compatible = "qcom,pmd8028-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pmg1110-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pmh0101-gpio", .data = (void *)18 },
-	{ .compatible = "qcom,pmh0104-gpio", .data = (void *)8 },
-	{ .compatible = "qcom,pmh0110-gpio", .data = (void *)14 },
-	{ .compatible = "qcom,pmi632-gpio", .data = (void *) 8 },
-	{ .compatible = "qcom,pmi8950-gpio", .data = (void *) 2 },
-	{ .compatible = "qcom,pmi8994-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pmi8998-gpio", .data = (void *) 14 },
-	{ .compatible = "qcom,pmih0108-gpio", .data = (void *) 18 },
-	{ .compatible = "qcom,pmiv0104-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pmk8350-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pmk8550-gpio", .data = (void *) 6 },
-	{ .compatible = "qcom,pmk8850-gpio", .data = (void *)8 },
-	{ .compatible = "qcom,pmm8155au-gpio", .data = (void *) 10 },
-	{ .compatible = "qcom,pmm8654au-gpio", .data = (void *) 12 },
+	{ .compatible = "qcom,pm8953-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pm8994-gpio", .data = PMIC_GPIOS(22) },
+	{ .compatible = "qcom,pm8994-mpp", .data = PMIC_MPPS(8) },
+	{ .compatible = "qcom,pm8998-gpio", .data = PMIC_GPIOS(26) },
+	{ .compatible = "qcom,pma8084-gpio", .data = PMIC_GPIOS(22) },
+	{ .compatible = "qcom,pma8084-mpp", .data = PMIC_MPPS(8) },
+	{ .compatible = "qcom,pmau0102-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pmc8380-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pmcx0102-gpio", .data = PMIC_GPIOS(14) },
+	{ .compatible = "qcom,pmd8028-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pmg1110-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pmh0101-gpio", .data = PMIC_GPIOS(18) },
+	{ .compatible = "qcom,pmh0104-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pmh0110-gpio", .data = PMIC_GPIOS(14) },
+	{ .compatible = "qcom,pmi632-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pmi8950-gpio", .data = PMIC_GPIOS(2) },
+	{ .compatible = "qcom,pmi8950-mpp", .data = PMIC_MPPS(4) },
+	{ .compatible = "qcom,pmi8994-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pmi8994-mpp", .data = PMIC_MPPS(4) },
+	{ .compatible = "qcom,pmi8998-gpio", .data = PMIC_GPIOS(14) },
+	{ .compatible = "qcom,pmih0108-gpio", .data = PMIC_GPIOS(18) },
+	{ .compatible = "qcom,pmiv0104-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pmk8350-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pmk8550-gpio", .data = PMIC_GPIOS(6) },
+	{ .compatible = "qcom,pmk8850-gpio", .data = PMIC_GPIOS(8) },
+	{ .compatible = "qcom,pmm8155au-gpio", .data = PMIC_GPIOS(10) },
+	{ .compatible = "qcom,pmm8654au-gpio", .data = PMIC_GPIOS(12) },
 	/* pmp8074 has 12 GPIOs with holes on 1 and 12 */
-	{ .compatible = "qcom,pmp8074-gpio", .data = (void *) 12 },
-	{ .compatible = "qcom,pmr735a-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pmr735b-gpio", .data = (void *) 4 },
-	{ .compatible = "qcom,pmr735d-gpio", .data = (void *) 2 },
+	{ .compatible = "qcom,pmp8074-gpio", .data = PMIC_GPIOS(12) },
+	{ .compatible = "qcom,pmr735a-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pmr735b-gpio", .data = PMIC_GPIOS(4) },
+	{ .compatible = "qcom,pmr735d-gpio", .data = PMIC_GPIOS(2) },
 	/* pms405 has 12 GPIOs with holes on 1, 9, and 10 */
-	{ .compatible = "qcom,pms405-gpio", .data = (void *) 12 },
+	{ .compatible = "qcom,pms405-gpio", .data = PMIC_GPIOS(12) },
 	/* pmx55 has 11 GPIOs with holes on 3, 7, 10, 11 */
-	{ .compatible = "qcom,pmx55-gpio", .data = (void *) 11 },
-	{ .compatible = "qcom,pmx65-gpio", .data = (void *) 16 },
-	{ .compatible = "qcom,pmx75-gpio", .data = (void *) 16 },
-	{ .compatible = "qcom,pmxr2230-gpio", .data = (void *) 12 },
+	{ .compatible = "qcom,pmx55-gpio", .data = PMIC_GPIOS(11) },
+	{ .compatible = "qcom,pmx65-gpio", .data = PMIC_GPIOS(16) },
+	{ .compatible = "qcom,pmx75-gpio", .data = PMIC_GPIOS(16) },
+	{ .compatible = "qcom,pmxr2230-gpio", .data = PMIC_GPIOS(12) },
 	{ },
 };
 
 MODULE_DEVICE_TABLE(of, pmic_gpio_of_match);
 
 static const struct platform_device_id pmic_gpio_id_table[] = {
-	{ .name = "pm6125-gpio", .driver_data = 9 },
-	{ .name = "pm7250b-gpio", .driver_data = 12 },
-	{ .name = "pm7325-gpio", .driver_data = 10 },
-	{ .name = "pm8150-gpio", .driver_data = 10 },
-	{ .name = "pm8150b-gpio", .driver_data = 12 },
-	{ .name = "pm8150c-gpio", .driver_data = 12 },
-	{ .name = "pm8150l-gpio", .driver_data = 12 },
-	{ .name = "pm8350c-gpio", .driver_data = 9 },
-	{ .name = "pmi632-gpio", .driver_data = 8 },
-	{ .name = "pmk8350-gpio", .driver_data = 4 },
+	{ .name = "pm6125-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(9) },
+	{ .name = "pm7250b-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(12) },
+	{ .name = "pm7325-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(10) },
+	{ .name = "pm8150-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(10) },
+	{ .name = "pm8150b-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(12) },
+	{ .name = "pm8150c-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(12) },
+	{ .name = "pm8150l-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(12) },
+	{ .name = "pm8350c-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(9) },
+	{ .name = "pmi632-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(8) },
+	{ .name = "pmk8350-gpio", .driver_data = (kernel_ulong_t)PMIC_GPIOS(4) },
 	{ }
 };
 MODULE_DEVICE_TABLE(platform, pmic_gpio_id_table);
@@ -1351,5 +2061,5 @@ static struct platform_driver pmic_gpio_driver = {
 module_platform_driver(pmic_gpio_driver);
 
 MODULE_AUTHOR("Ivan T. Ivanov <iivanov@mm-sol.com>");
-MODULE_DESCRIPTION("Qualcomm SPMI PMIC GPIO pin control driver");
+MODULE_DESCRIPTION("Qualcomm SPMI PMIC GPIO and MPP pin control driver");
 MODULE_LICENSE("GPL v2");
diff --git a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c b/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
deleted file mode 100644
index c30d1d960b77..000000000000
--- a/drivers/pinctrl/qcom/pinctrl-spmi-mpp.c
+++ /dev/null
@@ -1,1063 +0,0 @@
-// SPDX-License-Identifier: GPL-2.0-only
-/*
- * Copyright (c) 2012-2014, The Linux Foundation. All rights reserved.
- */
-
-#include <linux/gpio/driver.h>
-#include <linux/module.h>
-#include <linux/of.h>
-#include <linux/of_irq.h>
-#include <linux/platform_device.h>
-#include <linux/regmap.h>
-#include <linux/seq_file.h>
-#include <linux/slab.h>
-#include <linux/spmi.h>
-#include <linux/string_choices.h>
-#include <linux/types.h>
-
-#include <linux/pinctrl/pinconf-generic.h>
-#include <linux/pinctrl/pinconf.h>
-#include <linux/pinctrl/pinmux.h>
-
-#include <dt-bindings/pinctrl/qcom,pmic-mpp.h>
-
-#include "../core.h"
-#include "../pinctrl-utils.h"
-
-#define PMIC_MPP_ADDRESS_RANGE			0x100
-
-/*
- * Pull Up Values - it indicates whether a pull-up should be
- * applied for bidirectional mode only. The hardware ignores the
- * configuration when operating in other modes.
- */
-#define PMIC_MPP_PULL_UP_0P6KOHM		0
-#define PMIC_MPP_PULL_UP_10KOHM			1
-#define PMIC_MPP_PULL_UP_30KOHM			2
-#define PMIC_MPP_PULL_UP_OPEN			3
-
-/* type registers base address bases */
-#define PMIC_MPP_REG_TYPE			0x4
-#define PMIC_MPP_REG_SUBTYPE			0x5
-
-/* mpp peripheral type and subtype values */
-#define PMIC_MPP_TYPE				0x11
-#define PMIC_MPP_SUBTYPE_4CH_NO_ANA_OUT		0x3
-#define PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT	0x4
-#define PMIC_MPP_SUBTYPE_4CH_NO_SINK		0x5
-#define PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK	0x6
-#define PMIC_MPP_SUBTYPE_4CH_FULL_FUNC		0x7
-#define PMIC_MPP_SUBTYPE_8CH_FULL_FUNC		0xf
-
-#define PMIC_MPP_REG_RT_STS			0x10
-#define PMIC_MPP_REG_RT_STS_VAL_MASK		0x1
-
-/* control register base address bases */
-#define PMIC_MPP_REG_MODE_CTL			0x40
-#define PMIC_MPP_REG_DIG_VIN_CTL		0x41
-#define PMIC_MPP_REG_DIG_PULL_CTL		0x42
-#define PMIC_MPP_REG_DIG_IN_CTL			0x43
-#define PMIC_MPP_REG_EN_CTL			0x46
-#define PMIC_MPP_REG_AOUT_CTL			0x48
-#define PMIC_MPP_REG_AIN_CTL			0x4a
-#define PMIC_MPP_REG_SINK_CTL			0x4c
-
-/* PMIC_MPP_REG_MODE_CTL */
-#define PMIC_MPP_REG_MODE_VALUE_MASK		0x1
-#define PMIC_MPP_REG_MODE_FUNCTION_SHIFT	1
-#define PMIC_MPP_REG_MODE_FUNCTION_MASK		0x7
-#define PMIC_MPP_REG_MODE_DIR_SHIFT		4
-#define PMIC_MPP_REG_MODE_DIR_MASK		0x7
-
-/* PMIC_MPP_REG_DIG_VIN_CTL */
-#define PMIC_MPP_REG_VIN_SHIFT			0
-#define PMIC_MPP_REG_VIN_MASK			0x7
-
-/* PMIC_MPP_REG_DIG_PULL_CTL */
-#define PMIC_MPP_REG_PULL_SHIFT			0
-#define PMIC_MPP_REG_PULL_MASK			0x7
-
-/* PMIC_MPP_REG_EN_CTL */
-#define PMIC_MPP_REG_MASTER_EN_SHIFT		7
-
-/* PMIC_MPP_REG_AIN_CTL */
-#define PMIC_MPP_REG_AIN_ROUTE_SHIFT		0
-#define PMIC_MPP_REG_AIN_ROUTE_MASK		0x7
-
-#define PMIC_MPP_MODE_DIGITAL_INPUT		0
-#define PMIC_MPP_MODE_DIGITAL_OUTPUT		1
-#define PMIC_MPP_MODE_DIGITAL_BIDIR		2
-#define PMIC_MPP_MODE_ANALOG_BIDIR		3
-#define PMIC_MPP_MODE_ANALOG_INPUT		4
-#define PMIC_MPP_MODE_ANALOG_OUTPUT		5
-#define PMIC_MPP_MODE_CURRENT_SINK		6
-
-#define PMIC_MPP_SELECTOR_NORMAL		0
-#define PMIC_MPP_SELECTOR_PAIRED		1
-#define PMIC_MPP_SELECTOR_DTEST_FIRST		4
-
-#define PMIC_MPP_PHYSICAL_OFFSET		1
-
-/* Qualcomm specific pin configurations */
-#define PMIC_MPP_CONF_AMUX_ROUTE		(PIN_CONFIG_END + 1)
-#define PMIC_MPP_CONF_ANALOG_LEVEL		(PIN_CONFIG_END + 2)
-#define PMIC_MPP_CONF_DTEST_SELECTOR		(PIN_CONFIG_END + 3)
-#define PMIC_MPP_CONF_PAIRED			(PIN_CONFIG_END + 4)
-
-/**
- * struct pmic_mpp_pad - keep current MPP settings
- * @base: Address base in SPMI device.
- * @is_enabled: Set to false when MPP should be put in high Z state.
- * @out_value: Cached pin output value.
- * @output_enabled: Set to true if MPP output logic is enabled.
- * @input_enabled: Set to true if MPP input buffer logic is enabled.
- * @paired: Pin operates in paired mode
- * @has_pullup: Pin has support to configure pullup
- * @num_sources: Number of power-sources supported by this MPP.
- * @power_source: Current power-source used.
- * @amux_input: Set the source for analog input.
- * @aout_level: Analog output level
- * @pullup: Pullup resistor value. Valid in Bidirectional mode only.
- * @function: See pmic_mpp_functions[].
- * @drive_strength: Amount of current in sink mode
- * @dtest: DTEST route selector
- */
-struct pmic_mpp_pad {
-	u16		base;
-	bool		is_enabled;
-	bool		out_value;
-	bool		output_enabled;
-	bool		input_enabled;
-	bool		paired;
-	bool		has_pullup;
-	unsigned int	num_sources;
-	unsigned int	power_source;
-	unsigned int	amux_input;
-	unsigned int	aout_level;
-	unsigned int	pullup;
-	unsigned int	function;
-	unsigned int	drive_strength;
-	unsigned int	dtest;
-};
-
-struct pmic_mpp_state {
-	struct device	*dev;
-	struct regmap	*map;
-	struct pinctrl_dev *ctrl;
-	struct gpio_chip chip;
-	u8 usid;
-};
-
-static const struct pinconf_generic_params pmic_mpp_bindings[] = {
-	{"qcom,amux-route",	PMIC_MPP_CONF_AMUX_ROUTE,	0},
-	{"qcom,analog-level",	PMIC_MPP_CONF_ANALOG_LEVEL,	0},
-	{"qcom,dtest",		PMIC_MPP_CONF_DTEST_SELECTOR,	0},
-	{"qcom,paired",		PMIC_MPP_CONF_PAIRED,		0},
-};
-
-#ifdef CONFIG_DEBUG_FS
-static const struct pin_config_item pmic_conf_items[] = {
-	PCONFDUMP(PMIC_MPP_CONF_AMUX_ROUTE, "analog mux", NULL, true),
-	PCONFDUMP(PMIC_MPP_CONF_ANALOG_LEVEL, "analog level", NULL, true),
-	PCONFDUMP(PMIC_MPP_CONF_DTEST_SELECTOR, "dtest", NULL, true),
-	PCONFDUMP(PMIC_MPP_CONF_PAIRED, "paired", NULL, false),
-};
-#endif
-
-static const char *const pmic_mpp_groups[] = {
-	"mpp1", "mpp2", "mpp3", "mpp4", "mpp5", "mpp6", "mpp7", "mpp8",
-};
-
-#define PMIC_MPP_DIGITAL	0
-#define PMIC_MPP_ANALOG		1
-#define PMIC_MPP_SINK		2
-
-static const char *const pmic_mpp_functions[] = {
-	"digital", "analog", "sink"
-};
-
-static int pmic_mpp_read(struct pmic_mpp_state *state,
-			 struct pmic_mpp_pad *pad, unsigned int addr)
-{
-	unsigned int val;
-	int ret;
-
-	ret = regmap_read(state->map, pad->base + addr, &val);
-	if (ret < 0)
-		dev_err(state->dev, "read 0x%x failed\n", addr);
-	else
-		ret = val;
-
-	return ret;
-}
-
-static int pmic_mpp_write(struct pmic_mpp_state *state,
-			  struct pmic_mpp_pad *pad, unsigned int addr,
-			  unsigned int val)
-{
-	int ret;
-
-	ret = regmap_write(state->map, pad->base + addr, val);
-	if (ret < 0)
-		dev_err(state->dev, "write 0x%x failed\n", addr);
-
-	return ret;
-}
-
-static int pmic_mpp_get_groups_count(struct pinctrl_dev *pctldev)
-{
-	/* Every PIN is a group */
-	return pctldev->desc->npins;
-}
-
-static const char *pmic_mpp_get_group_name(struct pinctrl_dev *pctldev,
-					   unsigned pin)
-{
-	return pctldev->desc->pins[pin].name;
-}
-
-static int pmic_mpp_get_group_pins(struct pinctrl_dev *pctldev,
-				   unsigned pin,
-				   const unsigned **pins, unsigned *num_pins)
-{
-	*pins = &pctldev->desc->pins[pin].number;
-	*num_pins = 1;
-	return 0;
-}
-
-static const struct pinctrl_ops pmic_mpp_pinctrl_ops = {
-	.get_groups_count	= pmic_mpp_get_groups_count,
-	.get_group_name		= pmic_mpp_get_group_name,
-	.get_group_pins		= pmic_mpp_get_group_pins,
-	.dt_node_to_map		= pinconf_generic_dt_node_to_map_group,
-	.dt_free_map		= pinctrl_utils_free_map,
-};
-
-static int pmic_mpp_get_functions_count(struct pinctrl_dev *pctldev)
-{
-	return ARRAY_SIZE(pmic_mpp_functions);
-}
-
-static const char *pmic_mpp_get_function_name(struct pinctrl_dev *pctldev,
-					      unsigned function)
-{
-	return pmic_mpp_functions[function];
-}
-
-static int pmic_mpp_get_function_groups(struct pinctrl_dev *pctldev,
-					unsigned function,
-					const char *const **groups,
-					unsigned *const num_qgroups)
-{
-	*groups = pmic_mpp_groups;
-	*num_qgroups = pctldev->desc->npins;
-	return 0;
-}
-
-static int pmic_mpp_write_mode_ctl(struct pmic_mpp_state *state,
-				   struct pmic_mpp_pad *pad)
-{
-	unsigned int mode;
-	unsigned int sel;
-	unsigned int val;
-	unsigned int en;
-
-	switch (pad->function) {
-	case PMIC_MPP_ANALOG:
-		if (pad->input_enabled && pad->output_enabled)
-			mode = PMIC_MPP_MODE_ANALOG_BIDIR;
-		else if (pad->input_enabled)
-			mode = PMIC_MPP_MODE_ANALOG_INPUT;
-		else
-			mode = PMIC_MPP_MODE_ANALOG_OUTPUT;
-		break;
-	case PMIC_MPP_DIGITAL:
-		if (pad->input_enabled && pad->output_enabled)
-			mode = PMIC_MPP_MODE_DIGITAL_BIDIR;
-		else if (pad->input_enabled)
-			mode = PMIC_MPP_MODE_DIGITAL_INPUT;
-		else
-			mode = PMIC_MPP_MODE_DIGITAL_OUTPUT;
-		break;
-	case PMIC_MPP_SINK:
-	default:
-		mode = PMIC_MPP_MODE_CURRENT_SINK;
-		break;
-	}
-
-	if (pad->dtest)
-		sel = PMIC_MPP_SELECTOR_DTEST_FIRST + pad->dtest - 1;
-	else if (pad->paired)
-		sel = PMIC_MPP_SELECTOR_PAIRED;
-	else
-		sel = PMIC_MPP_SELECTOR_NORMAL;
-
-	en = !!pad->out_value;
-
-	val = mode << PMIC_MPP_REG_MODE_DIR_SHIFT |
-	      sel << PMIC_MPP_REG_MODE_FUNCTION_SHIFT |
-	      en;
-
-	return pmic_mpp_write(state, pad, PMIC_MPP_REG_MODE_CTL, val);
-}
-
-static int pmic_mpp_set_mux(struct pinctrl_dev *pctldev, unsigned function,
-				unsigned pin)
-{
-	struct pmic_mpp_state *state = pinctrl_dev_get_drvdata(pctldev);
-	struct pmic_mpp_pad *pad;
-	unsigned int val;
-	int ret;
-
-	pad = pctldev->desc->pins[pin].drv_data;
-
-	pad->function = function;
-
-	ret = pmic_mpp_write_mode_ctl(state, pad);
-	if (ret < 0)
-		return ret;
-
-	val = pad->is_enabled << PMIC_MPP_REG_MASTER_EN_SHIFT;
-
-	return pmic_mpp_write(state, pad, PMIC_MPP_REG_EN_CTL, val);
-}
-
-static const struct pinmux_ops pmic_mpp_pinmux_ops = {
-	.get_functions_count	= pmic_mpp_get_functions_count,
-	.get_function_name	= pmic_mpp_get_function_name,
-	.get_function_groups	= pmic_mpp_get_function_groups,
-	.set_mux		= pmic_mpp_set_mux,
-};
-
-static int pmic_mpp_config_get(struct pinctrl_dev *pctldev,
-			       unsigned int pin, unsigned long *config)
-{
-	unsigned param = pinconf_to_config_param(*config);
-	struct pmic_mpp_pad *pad;
-	unsigned arg = 0;
-
-	pad = pctldev->desc->pins[pin].drv_data;
-
-	switch (param) {
-	case PIN_CONFIG_BIAS_DISABLE:
-		if (pad->pullup != PMIC_MPP_PULL_UP_OPEN)
-			return -EINVAL;
-		arg = 1;
-		break;
-	case PIN_CONFIG_BIAS_PULL_UP:
-		switch (pad->pullup) {
-		case PMIC_MPP_PULL_UP_0P6KOHM:
-			arg = 600;
-			break;
-		case PMIC_MPP_PULL_UP_10KOHM:
-			arg = 10000;
-			break;
-		case PMIC_MPP_PULL_UP_30KOHM:
-			arg = 30000;
-			break;
-		default:
-			return -EINVAL;
-		}
-		break;
-	case PIN_CONFIG_BIAS_HIGH_IMPEDANCE:
-		if (pad->is_enabled)
-			return -EINVAL;
-		arg = 1;
-		break;
-	case PIN_CONFIG_POWER_SOURCE:
-		arg = pad->power_source;
-		break;
-	case PIN_CONFIG_INPUT_ENABLE:
-		if (!pad->input_enabled)
-			return -EINVAL;
-		arg = 1;
-		break;
-	case PIN_CONFIG_OUTPUT_ENABLE:
-		arg = pad->output_enabled;
-		break;
-	case PIN_CONFIG_LEVEL:
-		arg = pad->out_value;
-		break;
-	case PMIC_MPP_CONF_DTEST_SELECTOR:
-		arg = pad->dtest;
-		break;
-	case PMIC_MPP_CONF_AMUX_ROUTE:
-		arg = pad->amux_input;
-		break;
-	case PMIC_MPP_CONF_PAIRED:
-		if (!pad->paired)
-			return -EINVAL;
-		arg = 1;
-		break;
-	case PIN_CONFIG_DRIVE_STRENGTH:
-		arg = pad->drive_strength;
-		break;
-	case PMIC_MPP_CONF_ANALOG_LEVEL:
-		arg = pad->aout_level;
-		break;
-	default:
-		return -EINVAL;
-	}
-
-	/* Convert register value to pinconf value */
-	*config = pinconf_to_config_packed(param, arg);
-	return 0;
-}
-
-static int pmic_mpp_config_set(struct pinctrl_dev *pctldev, unsigned int pin,
-			       unsigned long *configs, unsigned nconfs)
-{
-	struct pmic_mpp_state *state = pinctrl_dev_get_drvdata(pctldev);
-	struct pmic_mpp_pad *pad;
-	unsigned param, arg;
-	unsigned int val;
-	int i, ret;
-
-	pad = pctldev->desc->pins[pin].drv_data;
-
-	/* Make it possible to enable the pin, by not setting high impedance */
-	pad->is_enabled = true;
-
-	for (i = 0; i < nconfs; i++) {
-		param = pinconf_to_config_param(configs[i]);
-		arg = pinconf_to_config_argument(configs[i]);
-
-		switch (param) {
-		case PIN_CONFIG_BIAS_DISABLE:
-			pad->pullup = PMIC_MPP_PULL_UP_OPEN;
-			break;
-		case PIN_CONFIG_BIAS_PULL_UP:
-			switch (arg) {
-			case 600:
-				pad->pullup = PMIC_MPP_PULL_UP_0P6KOHM;
-				break;
-			case 10000:
-				pad->pullup = PMIC_MPP_PULL_UP_10KOHM;
-				break;
-			case 30000:
-				pad->pullup = PMIC_MPP_PULL_UP_30KOHM;
-				break;
-			default:
-				return -EINVAL;
-			}
-			break;
-		case PIN_CONFIG_BIAS_HIGH_IMPEDANCE:
-			pad->is_enabled = false;
-			break;
-		case PIN_CONFIG_POWER_SOURCE:
-			if (arg >= pad->num_sources)
-				return -EINVAL;
-			pad->power_source = arg;
-			break;
-		case PIN_CONFIG_INPUT_ENABLE:
-			pad->input_enabled = arg ? true : false;
-			break;
-		case PIN_CONFIG_OUTPUT_ENABLE:
-			pad->output_enabled = arg ? true : false;
-			break;
-		case PIN_CONFIG_LEVEL:
-			pad->output_enabled = true;
-			pad->out_value = arg;
-			break;
-		case PMIC_MPP_CONF_DTEST_SELECTOR:
-			pad->dtest = arg;
-			break;
-		case PIN_CONFIG_DRIVE_STRENGTH:
-			pad->drive_strength = arg;
-			break;
-		case PMIC_MPP_CONF_AMUX_ROUTE:
-			if (arg >= PMIC_MPP_AMUX_ROUTE_ABUS4)
-				return -EINVAL;
-			pad->amux_input = arg;
-			break;
-		case PMIC_MPP_CONF_ANALOG_LEVEL:
-			pad->aout_level = arg;
-			break;
-		case PMIC_MPP_CONF_PAIRED:
-			pad->paired = !!arg;
-			break;
-		default:
-			return -EINVAL;
-		}
-	}
-
-	val = pad->power_source << PMIC_MPP_REG_VIN_SHIFT;
-
-	ret = pmic_mpp_write(state, pad, PMIC_MPP_REG_DIG_VIN_CTL, val);
-	if (ret < 0)
-		return ret;
-
-	if (pad->has_pullup) {
-		val = pad->pullup << PMIC_MPP_REG_PULL_SHIFT;
-
-		ret = pmic_mpp_write(state, pad, PMIC_MPP_REG_DIG_PULL_CTL,
-				     val);
-		if (ret < 0)
-			return ret;
-	}
-
-	val = pad->amux_input & PMIC_MPP_REG_AIN_ROUTE_MASK;
-
-	ret = pmic_mpp_write(state, pad, PMIC_MPP_REG_AIN_CTL, val);
-	if (ret < 0)
-		return ret;
-
-	ret = pmic_mpp_write(state, pad, PMIC_MPP_REG_AOUT_CTL, pad->aout_level);
-	if (ret < 0)
-		return ret;
-
-	ret = pmic_mpp_write_mode_ctl(state, pad);
-	if (ret < 0)
-		return ret;
-
-	ret = pmic_mpp_write(state, pad, PMIC_MPP_REG_SINK_CTL, pad->drive_strength);
-	if (ret < 0)
-		return ret;
-
-	val = pad->is_enabled << PMIC_MPP_REG_MASTER_EN_SHIFT;
-
-	return pmic_mpp_write(state, pad, PMIC_MPP_REG_EN_CTL, val);
-}
-
-static void pmic_mpp_config_dbg_show(struct pinctrl_dev *pctldev,
-				     struct seq_file *s, unsigned pin)
-{
-	struct pmic_mpp_state *state = pinctrl_dev_get_drvdata(pctldev);
-	struct pmic_mpp_pad *pad;
-	int ret;
-
-	static const char *const biases[] = {
-		"0.6kOhm", "10kOhm", "30kOhm", "Disabled"
-	};
-
-	pad = pctldev->desc->pins[pin].drv_data;
-
-	seq_printf(s, " mpp%-2d:", pin + PMIC_MPP_PHYSICAL_OFFSET);
-
-	if (!pad->is_enabled) {
-		seq_puts(s, " ---");
-	} else {
-
-		if (pad->input_enabled) {
-			ret = pmic_mpp_read(state, pad, PMIC_MPP_REG_RT_STS);
-			if (ret < 0)
-				return;
-
-			ret &= PMIC_MPP_REG_RT_STS_VAL_MASK;
-			pad->out_value = ret;
-		}
-
-		seq_printf(s, " %-4s", pad->output_enabled ? "out" : "in");
-		seq_printf(s, " %-7s", pmic_mpp_functions[pad->function]);
-		seq_printf(s, " vin-%d", pad->power_source);
-		seq_printf(s, " %d", pad->aout_level);
-		if (pad->has_pullup)
-			seq_printf(s, " %-8s", biases[pad->pullup]);
-		seq_printf(s, " %-4s", str_high_low(pad->out_value));
-		if (pad->dtest)
-			seq_printf(s, " dtest%d", pad->dtest);
-		if (pad->paired)
-			seq_puts(s, " paired");
-	}
-}
-
-static const struct pinconf_ops pmic_mpp_pinconf_ops = {
-	.is_generic = true,
-	.pin_config_group_get		= pmic_mpp_config_get,
-	.pin_config_group_set		= pmic_mpp_config_set,
-	.pin_config_group_dbg_show	= pmic_mpp_config_dbg_show,
-};
-
-static int pmic_mpp_direction_input(struct gpio_chip *chip, unsigned pin)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	unsigned long configs[2];
-
-	configs[0] = pinconf_to_config_packed(PIN_CONFIG_OUTPUT_ENABLE, 0);
-	configs[1] = pinconf_to_config_packed(PIN_CONFIG_INPUT_ENABLE, 1);
-
-	return pmic_mpp_config_set(state->ctrl, pin, configs,
-				   ARRAY_SIZE(configs));
-}
-
-static int pmic_mpp_direction_output(struct gpio_chip *chip,
-				     unsigned pin, int val)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	unsigned long configs[2];
-
-	configs[0] = pinconf_to_config_packed(PIN_CONFIG_INPUT_ENABLE, 0);
-	configs[1] = pinconf_to_config_packed(PIN_CONFIG_LEVEL, val);
-
-	return pmic_mpp_config_set(state->ctrl, pin, configs,
-				   ARRAY_SIZE(configs));
-}
-
-static int pmic_mpp_get_direction(struct gpio_chip *chip, unsigned int pin)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	struct pmic_mpp_pad *pad;
-
-	pad = state->ctrl->desc->pins[pin].drv_data;
-
-	if (!pad->is_enabled || pad->function != PMIC_MPP_DIGITAL ||
-	    (!pad->input_enabled && !pad->output_enabled))
-		return -EINVAL;
-
-	return pad->output_enabled ? GPIO_LINE_DIRECTION_OUT : GPIO_LINE_DIRECTION_IN;
-}
-
-static int pmic_mpp_get(struct gpio_chip *chip, unsigned pin)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	struct pmic_mpp_pad *pad;
-	int ret;
-
-	pad = state->ctrl->desc->pins[pin].drv_data;
-
-	if (!pad->is_enabled)
-		return -EINVAL;
-
-	if (pad->input_enabled) {
-		ret = pmic_mpp_read(state, pad, PMIC_MPP_REG_RT_STS);
-		if (ret < 0)
-			return ret;
-
-		pad->out_value = ret & PMIC_MPP_REG_RT_STS_VAL_MASK;
-	}
-
-	return !!pad->out_value;
-}
-
-static int pmic_mpp_set(struct gpio_chip *chip, unsigned int pin, int value)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	unsigned long config;
-
-	config = pinconf_to_config_packed(PIN_CONFIG_LEVEL, value);
-
-	return pmic_mpp_config_set(state->ctrl, pin, &config, 1);
-}
-
-static int pmic_mpp_of_xlate(struct gpio_chip *chip,
-			     const struct of_phandle_args *gpio_desc,
-			     u32 *flags)
-{
-	if (chip->of_gpio_n_cells < 2)
-		return -EINVAL;
-
-	if (flags)
-		*flags = gpio_desc->args[1];
-
-	return gpio_desc->args[0] - PMIC_MPP_PHYSICAL_OFFSET;
-}
-
-static void pmic_mpp_dbg_show(struct seq_file *s, struct gpio_chip *chip)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	unsigned i;
-
-	for (i = 0; i < chip->ngpio; i++) {
-		pmic_mpp_config_dbg_show(state->ctrl, s, i);
-		seq_puts(s, "\n");
-	}
-}
-
-static const struct gpio_chip pmic_mpp_gpio_template = {
-	.get_direction		= pmic_mpp_get_direction,
-	.direction_input	= pmic_mpp_direction_input,
-	.direction_output	= pmic_mpp_direction_output,
-	.get			= pmic_mpp_get,
-	.set			= pmic_mpp_set,
-	.request		= gpiochip_generic_request,
-	.free			= gpiochip_generic_free,
-	.of_xlate		= pmic_mpp_of_xlate,
-	.dbg_show		= pmic_mpp_dbg_show,
-};
-
-static int pmic_mpp_populate(struct pmic_mpp_state *state,
-			     struct pmic_mpp_pad *pad)
-{
-	int type, subtype, val, dir;
-	unsigned int sel;
-
-	type = pmic_mpp_read(state, pad, PMIC_MPP_REG_TYPE);
-	if (type < 0)
-		return type;
-
-	if (type != PMIC_MPP_TYPE) {
-		dev_err(state->dev, "incorrect block type 0x%x at 0x%x\n",
-			type, pad->base);
-		return -ENODEV;
-	}
-
-	subtype = pmic_mpp_read(state, pad, PMIC_MPP_REG_SUBTYPE);
-	if (subtype < 0)
-		return subtype;
-
-	switch (subtype) {
-	case PMIC_MPP_SUBTYPE_4CH_NO_ANA_OUT:
-	case PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT:
-	case PMIC_MPP_SUBTYPE_4CH_NO_SINK:
-	case PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK:
-	case PMIC_MPP_SUBTYPE_4CH_FULL_FUNC:
-		pad->num_sources = 4;
-		break;
-	case PMIC_MPP_SUBTYPE_8CH_FULL_FUNC:
-		pad->num_sources = 8;
-		break;
-	default:
-		dev_err(state->dev, "unknown MPP type 0x%x at 0x%x\n",
-			subtype, pad->base);
-		return -ENODEV;
-	}
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_MODE_CTL);
-	if (val < 0)
-		return val;
-
-	pad->out_value = val & PMIC_MPP_REG_MODE_VALUE_MASK;
-
-	dir = val >> PMIC_MPP_REG_MODE_DIR_SHIFT;
-	dir &= PMIC_MPP_REG_MODE_DIR_MASK;
-
-	switch (dir) {
-	case PMIC_MPP_MODE_DIGITAL_INPUT:
-		pad->input_enabled = true;
-		pad->output_enabled = false;
-		pad->function = PMIC_MPP_DIGITAL;
-		break;
-	case PMIC_MPP_MODE_DIGITAL_OUTPUT:
-		pad->input_enabled = false;
-		pad->output_enabled = true;
-		pad->function = PMIC_MPP_DIGITAL;
-		break;
-	case PMIC_MPP_MODE_DIGITAL_BIDIR:
-		pad->input_enabled = true;
-		pad->output_enabled = true;
-		pad->function = PMIC_MPP_DIGITAL;
-		break;
-	case PMIC_MPP_MODE_ANALOG_BIDIR:
-		pad->input_enabled = true;
-		pad->output_enabled = true;
-		pad->function = PMIC_MPP_ANALOG;
-		break;
-	case PMIC_MPP_MODE_ANALOG_INPUT:
-		pad->input_enabled = true;
-		pad->output_enabled = false;
-		pad->function = PMIC_MPP_ANALOG;
-		break;
-	case PMIC_MPP_MODE_ANALOG_OUTPUT:
-		pad->input_enabled = false;
-		pad->output_enabled = true;
-		pad->function = PMIC_MPP_ANALOG;
-		break;
-	case PMIC_MPP_MODE_CURRENT_SINK:
-		pad->input_enabled = false;
-		pad->output_enabled = true;
-		pad->function = PMIC_MPP_SINK;
-		break;
-	default:
-		dev_err(state->dev, "unknown MPP direction\n");
-		return -ENODEV;
-	}
-
-	sel = val >> PMIC_MPP_REG_MODE_FUNCTION_SHIFT;
-	sel &= PMIC_MPP_REG_MODE_FUNCTION_MASK;
-
-	if (sel >= PMIC_MPP_SELECTOR_DTEST_FIRST)
-		pad->dtest = sel + 1;
-	else if (sel == PMIC_MPP_SELECTOR_PAIRED)
-		pad->paired = true;
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_DIG_VIN_CTL);
-	if (val < 0)
-		return val;
-
-	pad->power_source = val >> PMIC_MPP_REG_VIN_SHIFT;
-	pad->power_source &= PMIC_MPP_REG_VIN_MASK;
-
-	if (subtype != PMIC_MPP_SUBTYPE_ULT_4CH_NO_ANA_OUT &&
-	    subtype != PMIC_MPP_SUBTYPE_ULT_4CH_NO_SINK) {
-		val = pmic_mpp_read(state, pad, PMIC_MPP_REG_DIG_PULL_CTL);
-		if (val < 0)
-			return val;
-
-		pad->pullup = val >> PMIC_MPP_REG_PULL_SHIFT;
-		pad->pullup &= PMIC_MPP_REG_PULL_MASK;
-		pad->has_pullup = true;
-	}
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_AIN_CTL);
-	if (val < 0)
-		return val;
-
-	pad->amux_input = val >> PMIC_MPP_REG_AIN_ROUTE_SHIFT;
-	pad->amux_input &= PMIC_MPP_REG_AIN_ROUTE_MASK;
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_SINK_CTL);
-	if (val < 0)
-		return val;
-
-	pad->drive_strength = val;
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_AOUT_CTL);
-	if (val < 0)
-		return val;
-
-	pad->aout_level = val;
-
-	val = pmic_mpp_read(state, pad, PMIC_MPP_REG_EN_CTL);
-	if (val < 0)
-		return val;
-
-	pad->is_enabled = !!val;
-
-	return 0;
-}
-
-static int pmic_mpp_domain_translate(struct irq_domain *domain,
-				      struct irq_fwspec *fwspec,
-				      unsigned long *hwirq,
-				      unsigned int *type)
-{
-	struct pmic_mpp_state *state = container_of(domain->host_data,
-						     struct pmic_mpp_state,
-						     chip);
-
-	if (fwspec->param_count != 2 ||
-	    fwspec->param[0] < 1 || fwspec->param[0] > state->chip.ngpio)
-		return -EINVAL;
-
-	*hwirq = fwspec->param[0] - PMIC_MPP_PHYSICAL_OFFSET;
-	*type = fwspec->param[1];
-
-	return 0;
-}
-
-static unsigned int pmic_mpp_child_offset_to_irq(struct gpio_chip *chip,
-						  unsigned int offset)
-{
-	return offset + PMIC_MPP_PHYSICAL_OFFSET;
-}
-
-static int pmic_mpp_child_to_parent_hwirq(struct gpio_chip *chip,
-					   unsigned int child_hwirq,
-					   unsigned int child_type,
-					   unsigned int *parent_hwirq,
-					   unsigned int *parent_type)
-{
-	*parent_hwirq = child_hwirq + 0xa0;
-	*parent_type = child_type;
-
-	return 0;
-}
-
-static int pmic_mpp_populate_parent_fwspec(struct gpio_chip *chip,
-					   union gpio_irq_fwspec *gfwspec,
-					   unsigned int parent_hwirq,
-					   unsigned int parent_type)
-{
-	struct pmic_mpp_state *state = gpiochip_get_data(chip);
-	struct irq_fwspec *fwspec = &gfwspec->fwspec;
-
-	fwspec->fwnode = chip->irq.parent_domain->fwnode;
-
-	fwspec->param_count = 4;
-	fwspec->param[0] = state->usid;
-	fwspec->param[1] = parent_hwirq;
-	/* param[2] must be left as 0 */
-	fwspec->param[3] = parent_type;
-
-	return 0;
-}
-
-static void pmic_mpp_irq_mask(struct irq_data *d)
-{
-	struct gpio_chip *gc = irq_data_get_irq_chip_data(d);
-
-	irq_chip_mask_parent(d);
-	gpiochip_disable_irq(gc, irqd_to_hwirq(d));
-}
-
-static void pmic_mpp_irq_unmask(struct irq_data *d)
-{
-	struct gpio_chip *gc = irq_data_get_irq_chip_data(d);
-
-	gpiochip_enable_irq(gc, irqd_to_hwirq(d));
-	irq_chip_unmask_parent(d);
-}
-
-static const struct irq_chip pmic_mpp_irq_chip = {
-	.name = "spmi-mpp",
-	.irq_ack = irq_chip_ack_parent,
-	.irq_mask = pmic_mpp_irq_mask,
-	.irq_unmask = pmic_mpp_irq_unmask,
-	.irq_set_type = irq_chip_set_type_parent,
-	.irq_set_wake = irq_chip_set_wake_parent,
-	.flags = IRQCHIP_MASK_ON_SUSPEND | IRQCHIP_IMMUTABLE,
-	GPIOCHIP_IRQ_RESOURCE_HELPERS,
-};
-
-static int pmic_mpp_probe(struct platform_device *pdev)
-{
-	struct irq_domain *parent_domain;
-	struct device_node *parent_node;
-	struct device *dev = &pdev->dev;
-	struct pinctrl_pin_desc *pindesc;
-	struct pinctrl_desc *pctrldesc;
-	struct pmic_mpp_pad *pad, *pads;
-	struct pmic_mpp_state *state;
-	struct gpio_irq_chip *girq;
-	int ret, npins, i;
-	u32 reg;
-
-	ret = of_property_read_u32(dev->of_node, "reg", &reg);
-	if (ret < 0) {
-		dev_err(dev, "missing base address");
-		return ret;
-	}
-
-	npins = (uintptr_t) device_get_match_data(&pdev->dev);
-
-	BUG_ON(npins > ARRAY_SIZE(pmic_mpp_groups));
-
-	state = devm_kzalloc_obj(dev, *state);
-	if (!state)
-		return -ENOMEM;
-
-	platform_set_drvdata(pdev, state);
-
-	state->dev = &pdev->dev;
-	state->map = dev_get_regmap(dev->parent, NULL);
-	state->usid = to_spmi_device(dev->parent)->usid;
-
-	pindesc = devm_kzalloc_objs(dev, *pindesc, npins);
-	if (!pindesc)
-		return -ENOMEM;
-
-	pads = devm_kzalloc_objs(dev, *pads, npins);
-	if (!pads)
-		return -ENOMEM;
-
-	pctrldesc = devm_kzalloc_obj(dev, *pctrldesc);
-	if (!pctrldesc)
-		return -ENOMEM;
-
-	pctrldesc->pctlops = &pmic_mpp_pinctrl_ops;
-	pctrldesc->pmxops = &pmic_mpp_pinmux_ops;
-	pctrldesc->confops = &pmic_mpp_pinconf_ops;
-	pctrldesc->owner = THIS_MODULE;
-	pctrldesc->name = dev_name(dev);
-	pctrldesc->pins = pindesc;
-	pctrldesc->npins = npins;
-
-	pctrldesc->num_custom_params = ARRAY_SIZE(pmic_mpp_bindings);
-	pctrldesc->custom_params = pmic_mpp_bindings;
-#ifdef CONFIG_DEBUG_FS
-	pctrldesc->custom_conf_items = pmic_conf_items;
-#endif
-
-	for (i = 0; i < npins; i++, pindesc++) {
-		pad = &pads[i];
-		pindesc->drv_data = pad;
-		pindesc->number = i;
-		pindesc->name = pmic_mpp_groups[i];
-
-		pad->base = reg + i * PMIC_MPP_ADDRESS_RANGE;
-
-		ret = pmic_mpp_populate(state, pad);
-		if (ret < 0)
-			return ret;
-	}
-
-	state->chip = pmic_mpp_gpio_template;
-	state->chip.parent = dev;
-	state->chip.base = -1;
-	state->chip.ngpio = npins;
-	state->chip.label = dev_name(dev);
-	state->chip.of_gpio_n_cells = 2;
-	state->chip.can_sleep = false;
-
-	state->ctrl = devm_pinctrl_register(dev, pctrldesc, state);
-	if (IS_ERR(state->ctrl))
-		return PTR_ERR(state->ctrl);
-
-	parent_node = of_irq_find_parent(state->dev->of_node);
-	if (!parent_node)
-		return -ENXIO;
-
-	parent_domain = irq_find_host(parent_node);
-	of_node_put(parent_node);
-	if (!parent_domain)
-		return -ENXIO;
-
-	girq = &state->chip.irq;
-	gpio_irq_chip_set_chip(girq, &pmic_mpp_irq_chip);
-	girq->default_type = IRQ_TYPE_NONE;
-	girq->handler = handle_level_irq;
-	girq->fwnode = dev_fwnode(state->dev);
-	girq->parent_domain = parent_domain;
-	girq->child_to_parent_hwirq = pmic_mpp_child_to_parent_hwirq;
-	girq->populate_parent_alloc_arg = pmic_mpp_populate_parent_fwspec;
-	girq->child_offset_to_irq = pmic_mpp_child_offset_to_irq;
-	girq->child_irq_domain_ops.translate = pmic_mpp_domain_translate;
-
-	ret = gpiochip_add_data(&state->chip, state);
-	if (ret) {
-		dev_err(state->dev, "can't add gpio chip\n");
-		return ret;
-	}
-
-	ret = gpiochip_add_pin_range(&state->chip, dev_name(dev), 0, 0, npins);
-	if (ret) {
-		dev_err(dev, "failed to add pin range\n");
-		goto err_range;
-	}
-
-	return 0;
-
-err_range:
-	gpiochip_remove(&state->chip);
-	return ret;
-}
-
-static void pmic_mpp_remove(struct platform_device *pdev)
-{
-	struct pmic_mpp_state *state = platform_get_drvdata(pdev);
-
-	gpiochip_remove(&state->chip);
-}
-
-static const struct of_device_id pmic_mpp_of_match[] = {
-	{ .compatible = "qcom,pm8019-mpp", .data = (void *) 6 },
-	{ .compatible = "qcom,pm8226-mpp", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8841-mpp", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8916-mpp", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8937-mpp", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8941-mpp", .data = (void *) 8 },
-	{ .compatible = "qcom,pm8950-mpp", .data = (void *) 4 },
-	{ .compatible = "qcom,pmi8950-mpp", .data = (void *) 4 },
-	{ .compatible = "qcom,pm8994-mpp", .data = (void *) 8 },
-	{ .compatible = "qcom,pma8084-mpp", .data = (void *) 8 },
-	{ .compatible = "qcom,pmi8994-mpp", .data = (void *) 4 },
-	{ },
-};
-
-MODULE_DEVICE_TABLE(of, pmic_mpp_of_match);
-
-static struct platform_driver pmic_mpp_driver = {
-	.driver = {
-		   .name = "qcom-spmi-mpp",
-		   .of_match_table = pmic_mpp_of_match,
-	},
-	.probe	= pmic_mpp_probe,
-	.remove = pmic_mpp_remove,
-};
-
-module_platform_driver(pmic_mpp_driver);
-
-MODULE_AUTHOR("Ivan T. Ivanov <iivanov@mm-sol.com>");
-MODULE_DESCRIPTION("Qualcomm SPMI PMIC MPP pin control driver");
-MODULE_ALIAS("platform:qcom-spmi-mpp");
-MODULE_LICENSE("GPL v2");

-- 
2.47.3

