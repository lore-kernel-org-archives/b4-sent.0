From: Devon Openheim <devopenm@proton.me>
Date: Tue, 22 Dec 2026 14:54:56 +0100
Subject: [PATCH v3 3/4] leds: flash: leds-qcom-flash: Add support for
 PMI8950 flash LED
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-pmi8950-flash-led-v3-3-c7502f8772c5@proton.me>
References: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
In-Reply-To: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797947713; l=28582;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=G0A/v8aUWi3x7XMuBtRtCyLP2fkO5EoeuBYjOPijyrg=;
 b=4k/sBBx/8Xo6/XTDhBkRXbBhPH3O6bSkA8UIzzyOuwdEqwaFd9c60HopnW1lQyO2885b51FbW
 evTm1+vyJ+OCO9y9Wv+dayurfVJfxvxVmrSmxePaJR4HwM5GaNWl4ub
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the 2-channel SPMI flash LED peripheral (PERPH_TYPE 0x18,
PERPH_SUBTYPE 0x01) found in Qualcomm PMI8950 PMICs.

Unlike the newer 3-channel and 4-channel MVFLASH blocks, the PMI8950
2-channel controller uses a single shared safety timer (0x40), shared max
current ceiling (0x41), per-channel current registers (0x42/0x43) at a
fixed 12.5 mA step for both flash and torch modes (up to 1 A flash and
200 mA torch per channel), and a secure-access protected torch enable
register (0xe4 unlocked via 0xd0 using regmap_multi_reg_write).

Implement full led-class-flash and optional V4L2 flash integration with
safe initialization, strict mutual exclusion across torch, software
strobe, and external hardware strobe modes, protection of the shared
safety timer across sibling channels, rising-edge generation on software
re-strobe, full shutdown serialization, DT lower-bound validation with
underflow guards, and clean hardware disable on unbind and shutdown
while preserving PMIC OTP strobe trigger bits [1:0], headroom, ramp
rate, and VPH droop defaults.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/leds/flash/Kconfig           |   2 +-
 drivers/leds/flash/leds-qcom-flash.c | 801 ++++++++++++++++++++++++++++++++++-
 2 files changed, 790 insertions(+), 13 deletions(-)

diff --git a/drivers/leds/flash/Kconfig b/drivers/leds/flash/Kconfig
index 9b6dd3f1f..848bd128c 100644
--- a/drivers/leds/flash/Kconfig
+++ b/drivers/leds/flash/Kconfig
@@ -83,7 +83,7 @@ config LEDS_QCOM_FLASH
 	select REGMAP
 	help
 	  This option enables support for the flash module found in Qualcomm
-	  Technologies, Inc. PMICs. The flash module can have 3 or 4 flash LED
+	  Technologies, Inc. PMICs. The flash module can have 2, 3 or 4 flash LED
 	  channels and each channel is programmable to support up to 1.5 A full
 	  scale current. It also supports connecting two channels' output together
 	  to supply one LED component to achieve current up to 2 A. In such case,
diff --git a/drivers/leds/flash/leds-qcom-flash.c b/drivers/leds/flash/leds-qcom-flash.c
index f1a7d64e1..7666032f0 100644
--- a/drivers/leds/flash/leds-qcom-flash.c
+++ b/drivers/leds/flash/leds-qcom-flash.c
@@ -23,10 +23,57 @@
 #define FLASH_TYPE_VAL			0x18
 
 #define FLASH_SUBTYPE_REG		0x05
-#define FLASH_SUBTYPE_3CH_PM8150_VAL	0x04
+#define FLASH_SUBTYPE_2CH_PMI8950_VAL	0x01
 #define FLASH_SUBTYPE_3CH_PMI8998_VAL	0x03
+#define FLASH_SUBTYPE_3CH_PM8150_VAL	0x04
 #define FLASH_SUBTYPE_4CH_VAL		0x07
 
+/* 2-channel (PMI8950) register definitions */
+#define FLASH_2CH_STATUS_REG		0x10
+#define FLASH_2CH_STS_LED0_ON		BIT(3)
+#define FLASH_2CH_STS_LED0_TIMEDOUT	BIT(2)
+#define FLASH_2CH_STS_LED1_ON		BIT(1)
+#define FLASH_2CH_STS_LED1_TIMEDOUT	BIT(0)
+#define FLASH_2CH_STS_ANY_ON		(FLASH_2CH_STS_LED0_ON | \
+					 FLASH_2CH_STS_LED1_ON)
+#define FLASH_2CH_STS_TIMEDOUT		(FLASH_2CH_STS_LED0_TIMEDOUT | \
+					 FLASH_2CH_STS_LED1_TIMEDOUT)
+
+#define FLASH_2CH_SAFETY_TIMER_REG	0x40
+#define FLASH_2CH_SAFETY_TIMER_MASK	GENMASK(6, 0)
+
+#define FLASH_2CH_MAX_CURR_REG		0x41
+#define FLASH_2CH_CURR_LED0_REG		0x42
+#define FLASH_2CH_CURR_LED1_REG		0x43
+#define FLASH_2CH_CLAMP_CURR_REG	0x44
+#define FLASH_2CH_CURR_MASK		GENMASK(6, 0)
+
+#define FLASH_2CH_ENABLE_CTRL_REG	0x46
+#define FLASH_2CH_ENABLE_MODULE		BIT(7)
+#define FLASH_2CH_ENABLE_LED0		BIT(6)
+#define FLASH_2CH_ENABLE_LED1		BIT(5)
+#define FLASH_2CH_ENABLE_MASK		GENMASK(7, 5)
+
+#define FLASH_2CH_STROBE_CTRL_REG	0x47
+#define FLASH_2CH_STROBE_LED0		BIT(7)
+#define FLASH_2CH_STROBE_LED1		BIT(6)
+#define FLASH_2CH_STROBE_HW		BIT(2)
+#define FLASH_2CH_STROBE_MASK		(FLASH_2CH_STROBE_LED0 | \
+					 FLASH_2CH_STROBE_LED1 | \
+					 FLASH_2CH_STROBE_HW)
+
+#define FLASH_2CH_TMR_CTRL_REG		0x48
+#define FLASH_2CH_TMR_CTRL_MASK		GENMASK(1, 0)
+#define FLASH_2CH_TMR_SAFETY		0x00
+
+#define FLASH_2CH_SEC_ACCESS_REG	0xd0
+#define FLASH_2CH_SEC_ACCESS_UNLOCK	0xa5
+
+#define FLASH_2CH_LED_TORCH_REG		0xe4
+#define FLASH_2CH_TORCH_MASK		GENMASK(1, 0)
+#define FLASH_2CH_TORCH_ENABLE		0x00
+#define FLASH_2CH_TORCH_DISABLE		0x03
+
 #define FLASH_STS_3CH_OTST1		BIT(0)
 #define FLASH_STS_3CH_OTST2		BIT(1)
 #define FLASH_STS_3CH_OTST3		BIT(2)
@@ -70,6 +117,11 @@
 #define FLASH_CURRENT_DEFAULT_UA	1000000
 #define TORCH_CURRENT_DEFAULT_UA	200000
 
+#define FLASH_2CH_CURRENT_MAX_UA	1000000
+#define FLASH_2CH_TORCH_CURRENT_MAX_UA	200000
+#define FLASH_2CH_MAX_LEVEL		0x4f
+#define FLASH_2CH_TORCH_MAX_LEVEL	0x0f
+
 #define TORCH_IRES_UA			5000
 #define FLASH_IRES_UA			12500
 
@@ -95,6 +147,7 @@
 					 LED_FAULT_TIMEOUT)
 
 enum hw_type {
+	QCOM_FLASH_2CH,
 	QCOM_MVFLASH_3CH,
 	QCOM_MVFLASH_4CH,
 };
@@ -206,8 +259,13 @@ struct qcom_flash_data {
 	u8				leds_count;
 	u8				max_channels;
 	u8				chan_en_bits;
+	u8				torch_chan_mask;
+	u8				sw_strobe_mask;
+	u8				hw_strobe_mask;
+	u8				active_timer_reg;
 	u8				revision;
 	u8				torch_clamp;
+	u8				max_flash_curr_reg;
 	bool				shutting_down;
 };
 
@@ -718,6 +776,694 @@ static const struct qcom_flash_hw_ops qcom_mvflash_ops = {
 	.shutdown = qcom_mvflash_shutdown,
 };
 
+/* 2-channel PMI8950 (subtype 0x01) helpers */
+static u8 qcom_flash_2ch_chan_mask(const struct qcom_flash_led *led)
+{
+	u8 mask = 0;
+	int i;
+
+	for (i = 0; i < led->chan_count; i++)
+		mask |= BIT(led->chan_id[i]);
+
+	return mask;
+}
+
+static u8 qcom_flash_2ch_enable_bits(u8 chan_mask)
+{
+	u8 bits = 0;
+
+	if (chan_mask & BIT(0))
+		bits |= FLASH_2CH_ENABLE_LED0;
+	if (chan_mask & BIT(1))
+		bits |= FLASH_2CH_ENABLE_LED1;
+
+	return bits;
+}
+
+static u8 qcom_flash_2ch_strobe_bits(u8 chan_mask)
+{
+	u8 bits = 0;
+
+	if (chan_mask & BIT(0))
+		bits |= FLASH_2CH_STROBE_LED0;
+	if (chan_mask & BIT(1))
+		bits |= FLASH_2CH_STROBE_LED1;
+
+	return bits;
+}
+
+static u8 qcom_flash_2ch_status_on_bits(u8 chan_mask)
+{
+	u8 bits = 0;
+
+	if (chan_mask & BIT(0))
+		bits |= FLASH_2CH_STS_LED0_ON;
+	if (chan_mask & BIT(1))
+		bits |= FLASH_2CH_STS_LED1_ON;
+
+	return bits;
+}
+
+static u8 qcom_flash_2ch_timeout_bits(u8 chan_mask)
+{
+	u8 bits = 0;
+
+	if (chan_mask & BIT(0))
+		bits |= FLASH_2CH_STS_LED0_TIMEDOUT;
+	if (chan_mask & BIT(1))
+		bits |= FLASH_2CH_STS_LED1_TIMEDOUT;
+
+	return bits;
+}
+
+static u8 qcom_flash_2ch_ua_to_reg(u32 ua, u8 max_level)
+{
+	if (ua <= FLASH_IRES_UA)
+		return 0;
+
+	return min_t(u8, (ua - FLASH_IRES_UA) / FLASH_IRES_UA, max_level);
+}
+
+static int qcom_flash_2ch_torch_reg_set(struct qcom_flash_data *flash_data, bool enable)
+{
+	u32 val, target = enable ? FLASH_2CH_TORCH_ENABLE : FLASH_2CH_TORCH_DISABLE;
+	int rc;
+
+	rc = regmap_read(flash_data->regmap,
+			 flash_data->reg_base + FLASH_2CH_LED_TORCH_REG, &val);
+	if (rc)
+		return rc;
+
+	if ((val & FLASH_2CH_TORCH_MASK) == target)
+		return 0;
+
+	/*
+	 * LED_TORCH (0xe4) is secure-access protected; SEC_ACCESS (0xd0) must
+	 * be unlocked with 0xa5 immediately before the write with no
+	 * intervening register access.
+	 */
+	const struct reg_sequence seq[] = {
+		{
+			.reg = flash_data->reg_base + FLASH_2CH_SEC_ACCESS_REG,
+			.def = FLASH_2CH_SEC_ACCESS_UNLOCK,
+		},
+		{
+			.reg = flash_data->reg_base + FLASH_2CH_LED_TORCH_REG,
+			.def = (val & ~FLASH_2CH_TORCH_MASK) | target,
+		},
+	};
+
+	return regmap_multi_reg_write(flash_data->regmap, seq, ARRAY_SIZE(seq));
+}
+
+static void qcom_flash_2ch_clear_state(struct qcom_flash_data *flash_data)
+{
+	int i;
+
+	flash_data->chan_en_bits = 0;
+	flash_data->torch_chan_mask = 0;
+	flash_data->sw_strobe_mask = 0;
+	flash_data->hw_strobe_mask = 0;
+	flash_data->active_timer_reg = 0;
+	for (i = 0; i < flash_data->leds_count; i++)
+		flash_data->leds[i].enabled = false;
+}
+
+static int qcom_flash_2ch_clear_status(struct qcom_flash_data *flash_data)
+{
+	u32 enable_val;
+	int rc;
+
+	rc = regmap_read(flash_data->regmap,
+			 flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+			 &enable_val);
+	if (rc)
+		return rc;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				FLASH_2CH_ENABLE_MASK, 0);
+	if (rc)
+		return rc;
+
+	return regmap_update_bits(flash_data->regmap,
+				  flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				  FLASH_2CH_ENABLE_MASK, enable_val);
+}
+
+static int qcom_flash_2ch_reset_timeout(struct qcom_flash_data *flash_data)
+{
+	int rc_strobe, rc_en;
+
+	if (flash_data->hw_strobe_mask)
+		return -EBUSY;
+
+	rc_strobe = regmap_update_bits(flash_data->regmap,
+				       flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				       FLASH_2CH_STROBE_MASK, 0);
+	rc_en = regmap_update_bits(flash_data->regmap,
+				   flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				   FLASH_2CH_ENABLE_MASK, 0);
+	if (!rc_en)
+		qcom_flash_2ch_clear_state(flash_data);
+
+	return rc_strobe ? rc_strobe : rc_en;
+}
+
+static void qcom_flash_2ch_force_off(struct qcom_flash_data *flash_data)
+{
+	int rc_en;
+
+	regmap_update_bits(flash_data->regmap,
+			   flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+			   FLASH_2CH_STROBE_MASK, 0);
+	rc_en = regmap_update_bits(flash_data->regmap,
+				   flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				   FLASH_2CH_ENABLE_MASK, 0);
+	qcom_flash_2ch_torch_reg_set(flash_data, false);
+	if (!rc_en)
+		qcom_flash_2ch_clear_state(flash_data);
+}
+
+static int qcom_flash_2ch_init(struct device *dev, struct qcom_flash_data *flash_data)
+{
+	u8 clamp_reg = min_t(u8, flash_data->torch_clamp, FLASH_2CH_TORCH_MAX_LEVEL);
+	int rc;
+
+	/*
+	 * Ensure strobes and module are disabled and hardware safety timer mode
+	 * is selected while preserving PMIC OTP headroom, ramp, and VPH droop
+	 * configuration.
+	 */
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				FLASH_2CH_STROBE_MASK, 0);
+	if (rc)
+		return rc;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				FLASH_2CH_ENABLE_MASK, 0);
+	if (rc)
+		return rc;
+
+	rc = qcom_flash_2ch_torch_reg_set(flash_data, false);
+	if (rc)
+		return rc;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_TMR_CTRL_REG,
+				FLASH_2CH_TMR_CTRL_MASK, FLASH_2CH_TMR_SAFETY);
+	if (rc)
+		return rc;
+
+	return regmap_update_bits(flash_data->regmap,
+				  flash_data->reg_base + FLASH_2CH_CLAMP_CURR_REG,
+				  FLASH_2CH_CURR_MASK, clamp_reg);
+}
+
+static int qcom_flash_2ch_set_chan_curr(struct qcom_flash_led *led, u8 curr_reg)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	int i, rc;
+
+	for (i = 0; i < led->chan_count; i++) {
+		u32 reg = flash_data->reg_base + FLASH_2CH_CURR_LED0_REG + led->chan_id[i];
+
+		rc = regmap_update_bits(flash_data->regmap, reg,
+					FLASH_2CH_CURR_MASK, curr_reg);
+		if (rc)
+			return rc;
+	}
+
+	return 0;
+}
+
+static int qcom_flash_2ch_program_flash(struct qcom_flash_led *led, u8 *timer_reg_out)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 chan_mask = qcom_flash_2ch_chan_mask(led);
+	u32 status, chan_ua, max_chan_ua, timeout_ms;
+	u8 curr_reg, max_reg, timer_reg, active_mask;
+	int rc;
+
+	rc = regmap_read(flash_data->regmap,
+			 flash_data->reg_base + FLASH_2CH_STATUS_REG, &status);
+	if (rc)
+		return rc;
+
+	if (!flash_data->hw_strobe_mask &&
+	    (status & FLASH_2CH_STS_TIMEDOUT) &&
+	    !(status & FLASH_2CH_STS_ANY_ON)) {
+		rc = qcom_flash_2ch_reset_timeout(flash_data);
+		if (rc)
+			return rc;
+	}
+
+	timeout_ms = clamp_t(u32, led->flash_timeout_ms,
+			     FLASH_TIMER_STEP_MS, led->max_timeout_ms);
+	timer_reg = (timeout_ms >= FLASH_TIMER_STEP_MS) ?
+		min_t(u32, (timeout_ms - FLASH_TIMER_STEP_MS) / FLASH_TIMER_STEP_MS,
+		      FLASH_2CH_SAFETY_TIMER_MASK) : 0;
+
+	active_mask = flash_data->sw_strobe_mask | flash_data->hw_strobe_mask;
+	if ((active_mask & ~chan_mask) && timer_reg != flash_data->active_timer_reg)
+		return -EBUSY;
+
+	max_chan_ua = min_t(u32, led->max_flash_current_ua / led->chan_count,
+			    FLASH_2CH_CURRENT_MAX_UA);
+	chan_ua = clamp_t(u32, led->flash_current_ua / led->chan_count,
+			  FLASH_IRES_UA, max_chan_ua);
+	curr_reg = qcom_flash_2ch_ua_to_reg(chan_ua, FLASH_2CH_MAX_LEVEL);
+	max_reg = min_t(u8, flash_data->max_flash_curr_reg, FLASH_2CH_MAX_LEVEL);
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_MAX_CURR_REG,
+				FLASH_2CH_CURR_MASK, max_reg);
+	if (rc)
+		return rc;
+
+	rc = qcom_flash_2ch_set_chan_curr(led, curr_reg);
+	if (rc)
+		return rc;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_SAFETY_TIMER_REG,
+				FLASH_2CH_SAFETY_TIMER_MASK, timer_reg);
+	if (rc)
+		return rc;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_TMR_CTRL_REG,
+				FLASH_2CH_TMR_CTRL_MASK, FLASH_2CH_TMR_SAFETY);
+	if (rc)
+		return rc;
+
+	*timer_reg_out = timer_reg;
+	return 0;
+}
+
+static int qcom_flash_2ch_strobe_set(struct qcom_flash_led *led, bool state)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 chan_mask = qcom_flash_2ch_chan_mask(led);
+	u8 strobe_bits = qcom_flash_2ch_strobe_bits(chan_mask);
+	u8 en_val, prev_en_val, timer_reg;
+	int rc;
+
+	mutex_lock(&flash_data->lock);
+	if (flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
+	if (!state) {
+		u8 new_en, new_sw, clear_mask;
+
+		if (!(flash_data->sw_strobe_mask & chan_mask)) {
+			rc = 0;
+			goto unlock;
+		}
+
+		new_en = flash_data->chan_en_bits & ~chan_mask;
+		new_sw = flash_data->sw_strobe_mask & ~chan_mask;
+		clear_mask = strobe_bits |
+			     (flash_data->hw_strobe_mask ? 0 : FLASH_2CH_STROBE_HW);
+
+		rc = regmap_update_bits(flash_data->regmap,
+					flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+					clear_mask, 0);
+		if (rc)
+			goto unlock;
+
+		en_val = new_en ? (FLASH_2CH_ENABLE_MODULE |
+				   qcom_flash_2ch_enable_bits(new_en)) : 0;
+
+		rc = regmap_update_bits(flash_data->regmap,
+					flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+					FLASH_2CH_ENABLE_MASK, en_val);
+		if (rc)
+			goto unlock;
+
+		flash_data->chan_en_bits = new_en;
+		flash_data->sw_strobe_mask = new_sw;
+		if (!new_en)
+			flash_data->active_timer_reg = 0;
+		led->enabled = false;
+		goto unlock;
+	}
+
+	if (flash_data->torch_chan_mask || flash_data->hw_strobe_mask) {
+		rc = -EBUSY;
+		goto unlock;
+	}
+
+	rc = qcom_flash_2ch_program_flash(led, &timer_reg);
+	if (rc)
+		goto unlock;
+
+	prev_en_val = flash_data->chan_en_bits ?
+		(FLASH_2CH_ENABLE_MODULE |
+		 qcom_flash_2ch_enable_bits(flash_data->chan_en_bits)) : 0;
+	en_val = FLASH_2CH_ENABLE_MODULE |
+		 qcom_flash_2ch_enable_bits(flash_data->chan_en_bits | chan_mask);
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				FLASH_2CH_ENABLE_MASK, en_val);
+	if (rc)
+		goto unlock;
+
+	/* Force a rising edge if this channel's strobe bit is already asserted */
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				strobe_bits | FLASH_2CH_STROBE_HW, 0);
+	if (rc) {
+		regmap_update_bits(flash_data->regmap,
+				   flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				   FLASH_2CH_ENABLE_MASK, prev_en_val);
+		goto unlock;
+	}
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				strobe_bits, strobe_bits);
+	if (rc) {
+		regmap_update_bits(flash_data->regmap,
+				   flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				   FLASH_2CH_ENABLE_MASK, prev_en_val);
+		goto unlock;
+	}
+
+	flash_data->chan_en_bits |= chan_mask;
+	flash_data->sw_strobe_mask |= chan_mask;
+	flash_data->active_timer_reg = timer_reg;
+	led->enabled = true;
+
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
+}
+
+static int qcom_flash_2ch_strobe_get(struct qcom_flash_led *led, bool *state)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 on_bits = qcom_flash_2ch_status_on_bits(qcom_flash_2ch_chan_mask(led));
+	u32 status;
+	int rc = 0;
+
+	mutex_lock(&flash_data->lock);
+	if (flash_data->shutting_down || flash_data->torch_chan_mask) {
+		*state = false;
+		goto unlock;
+	}
+
+	rc = regmap_read(flash_data->regmap,
+			 flash_data->reg_base + FLASH_2CH_STATUS_REG, &status);
+	if (!rc)
+		*state = !!(status & on_bits);
+
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
+}
+
+static int qcom_flash_2ch_fault_get(struct qcom_flash_led *led, u32 *fault)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 timeout_bits = qcom_flash_2ch_timeout_bits(qcom_flash_2ch_chan_mask(led));
+	u32 status;
+	int rc;
+
+	mutex_lock(&flash_data->lock);
+	if (flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
+	rc = regmap_read(flash_data->regmap,
+			 flash_data->reg_base + FLASH_2CH_STATUS_REG, &status);
+	if (!rc)
+		*fault = (status & timeout_bits) ? LED_FAULT_TIMEOUT : 0;
+
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
+}
+
+static int qcom_flash_2ch_torch_set(struct qcom_flash_led *led,
+				    enum led_brightness brightness)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 chan_mask = qcom_flash_2ch_chan_mask(led);
+	u8 strobe_bits = qcom_flash_2ch_strobe_bits(chan_mask);
+	u32 current_ua, max_chan_ua, chan_ua, status;
+	u8 curr_reg, max_reg, max_curr_reg, strobe_mask;
+	int rc;
+
+	mutex_lock(&flash_data->lock);
+	if (flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
+	if (brightness == LED_OFF) {
+		u8 new_torch;
+
+		if (!(flash_data->torch_chan_mask & chan_mask)) {
+			rc = 0;
+			goto unlock;
+		}
+
+		new_torch = flash_data->torch_chan_mask & ~chan_mask;
+		rc = regmap_update_bits(flash_data->regmap,
+					flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+					strobe_bits | (flash_data->hw_strobe_mask ?
+						       0 : FLASH_2CH_STROBE_HW), 0);
+		if (rc)
+			goto unlock;
+
+		if (!new_torch) {
+			rc = regmap_update_bits(flash_data->regmap,
+						flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+						FLASH_2CH_ENABLE_MASK, 0);
+			if (rc)
+				goto unlock;
+		}
+
+		flash_data->torch_chan_mask = new_torch;
+		led->enabled = false;
+
+		if (!new_torch)
+			rc = qcom_flash_2ch_torch_reg_set(flash_data, false);
+		goto unlock;
+	}
+
+	if (flash_data->hw_strobe_mask) {
+		rc = -EBUSY;
+		goto unlock;
+	}
+
+	if (flash_data->sw_strobe_mask) {
+		rc = regmap_read(flash_data->regmap,
+				 flash_data->reg_base + FLASH_2CH_STATUS_REG, &status);
+		if (rc)
+			goto unlock;
+
+		if ((status & FLASH_2CH_STS_TIMEDOUT) &&
+		    !(status & FLASH_2CH_STS_ANY_ON)) {
+			rc = qcom_flash_2ch_reset_timeout(flash_data);
+			if (rc)
+				goto unlock;
+		} else {
+			rc = -EBUSY;
+			goto unlock;
+		}
+	}
+
+	max_chan_ua = min_t(u32, led->max_torch_current_ua / led->chan_count,
+			    FLASH_2CH_TORCH_CURRENT_MAX_UA);
+	current_ua = DIV_ROUND_CLOSEST(brightness * led->max_torch_current_ua, LED_FULL);
+	chan_ua = clamp_t(u32, DIV_ROUND_CLOSEST(current_ua, led->chan_count),
+			  FLASH_IRES_UA, max_chan_ua);
+	max_curr_reg = qcom_flash_2ch_ua_to_reg(max_chan_ua, FLASH_2CH_TORCH_MAX_LEVEL);
+	curr_reg = (chan_ua >= FLASH_IRES_UA) ?
+		min_t(u8, DIV_ROUND_CLOSEST(chan_ua - FLASH_IRES_UA, FLASH_IRES_UA),
+		      max_curr_reg) : 0;
+
+	rc = qcom_flash_2ch_set_chan_curr(led, curr_reg);
+	if (rc)
+		goto unlock;
+
+	if (flash_data->torch_chan_mask) {
+		rc = qcom_flash_2ch_clear_status(flash_data);
+		if (rc)
+			goto unlock;
+	} else {
+		rc = regmap_read(flash_data->regmap,
+				 flash_data->reg_base + FLASH_2CH_STATUS_REG, &status);
+		if (rc)
+			goto unlock;
+
+		if ((status & FLASH_2CH_STS_TIMEDOUT) &&
+		    !(status & FLASH_2CH_STS_ANY_ON)) {
+			rc = regmap_update_bits(flash_data->regmap,
+						flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+						FLASH_2CH_ENABLE_MASK, 0);
+			if (rc)
+				goto unlock;
+		}
+
+		max_reg = min_t(u8, flash_data->torch_clamp, FLASH_2CH_TORCH_MAX_LEVEL);
+		rc = regmap_update_bits(flash_data->regmap,
+					flash_data->reg_base + FLASH_2CH_MAX_CURR_REG,
+					FLASH_2CH_CURR_MASK, max_reg);
+		if (rc)
+			goto unlock;
+	}
+
+	rc = qcom_flash_2ch_torch_reg_set(flash_data, true);
+	if (rc)
+		goto err_off;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				FLASH_2CH_ENABLE_MASK, FLASH_2CH_ENABLE_MODULE);
+	if (rc)
+		goto err_off;
+
+	strobe_mask = strobe_bits |
+		      (flash_data->hw_strobe_mask ? 0 : FLASH_2CH_STROBE_HW);
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				strobe_mask, strobe_bits);
+	if (rc)
+		goto err_off;
+
+	flash_data->torch_chan_mask |= chan_mask;
+	led->enabled = true;
+	goto unlock;
+
+err_off:
+	if (!flash_data->torch_chan_mask)
+		qcom_flash_2ch_force_off(flash_data);
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
+}
+
+#if IS_ENABLED(CONFIG_V4L2_FLASH_LED_CLASS)
+static int qcom_flash_2ch_external_strobe_set(struct qcom_flash_led *led, bool enable)
+{
+	struct qcom_flash_data *flash_data = led->flash_data;
+	u8 chan_mask = qcom_flash_2ch_chan_mask(led);
+	u8 strobe_bits = qcom_flash_2ch_strobe_bits(chan_mask);
+	u8 en_val, prev_en_val, timer_reg;
+	int rc;
+
+	mutex_lock(&flash_data->lock);
+	if (flash_data->shutting_down) {
+		rc = -ESHUTDOWN;
+		goto unlock;
+	}
+
+	if (!enable) {
+		u8 new_en, new_hw;
+
+		if (!(flash_data->hw_strobe_mask & chan_mask)) {
+			rc = 0;
+			goto unlock;
+		}
+
+		new_hw = flash_data->hw_strobe_mask & ~chan_mask;
+		if (!new_hw) {
+			rc = regmap_update_bits(flash_data->regmap,
+						flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+						FLASH_2CH_STROBE_HW, 0);
+			if (rc)
+				goto unlock;
+		}
+
+		new_en = flash_data->chan_en_bits & ~chan_mask;
+		en_val = new_en ? (FLASH_2CH_ENABLE_MODULE |
+				   qcom_flash_2ch_enable_bits(new_en)) : 0;
+
+		rc = regmap_update_bits(flash_data->regmap,
+					flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+					FLASH_2CH_ENABLE_MASK, en_val);
+		if (rc)
+			goto unlock;
+
+		flash_data->hw_strobe_mask = new_hw;
+		flash_data->chan_en_bits = new_en;
+		if (!new_en)
+			flash_data->active_timer_reg = 0;
+		led->enabled = false;
+		goto unlock;
+	}
+
+	if (flash_data->torch_chan_mask || flash_data->sw_strobe_mask) {
+		rc = -EBUSY;
+		goto unlock;
+	}
+
+	rc = qcom_flash_2ch_program_flash(led, &timer_reg);
+	if (rc)
+		goto unlock;
+
+	prev_en_val = flash_data->chan_en_bits ?
+		(FLASH_2CH_ENABLE_MODULE |
+		 qcom_flash_2ch_enable_bits(flash_data->chan_en_bits)) : 0;
+	en_val = FLASH_2CH_ENABLE_MODULE |
+		 qcom_flash_2ch_enable_bits(flash_data->chan_en_bits | chan_mask);
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				FLASH_2CH_ENABLE_MASK, en_val);
+	if (rc)
+		goto unlock;
+
+	rc = regmap_update_bits(flash_data->regmap,
+				flash_data->reg_base + FLASH_2CH_STROBE_CTRL_REG,
+				FLASH_2CH_STROBE_HW | strobe_bits,
+				FLASH_2CH_STROBE_HW);
+	if (rc) {
+		regmap_update_bits(flash_data->regmap,
+				   flash_data->reg_base + FLASH_2CH_ENABLE_CTRL_REG,
+				   FLASH_2CH_ENABLE_MASK, prev_en_val);
+		goto unlock;
+	}
+
+	flash_data->chan_en_bits |= chan_mask;
+	flash_data->hw_strobe_mask |= chan_mask;
+	flash_data->active_timer_reg = timer_reg;
+	led->enabled = true;
+
+unlock:
+	mutex_unlock(&flash_data->lock);
+	return rc;
+}
+#endif
+
+static void qcom_flash_2ch_shutdown(struct qcom_flash_data *flash_data)
+{
+	mutex_lock(&flash_data->lock);
+	flash_data->shutting_down = true;
+	qcom_flash_2ch_force_off(flash_data);
+	qcom_flash_2ch_clear_state(flash_data);
+	mutex_unlock(&flash_data->lock);
+}
+
+static const struct qcom_flash_hw_ops qcom_flash_2ch_ops = {
+	.init = qcom_flash_2ch_init,
+	.flash_strobe_set = qcom_flash_2ch_strobe_set,
+	.flash_strobe_get = qcom_flash_2ch_strobe_get,
+	.flash_fault_get = qcom_flash_2ch_fault_get,
+	.torch_brightness_set = qcom_flash_2ch_torch_set,
+#if IS_ENABLED(CONFIG_V4L2_FLASH_LED_CLASS)
+	.external_strobe_set = qcom_flash_2ch_external_strobe_set,
+#endif
+	.shutdown = qcom_flash_2ch_shutdown,
+};
+
 static inline struct qcom_flash_led *flcdev_to_qcom_fled(struct led_classdev_flash *flcdev)
 {
 	return container_of(flcdev, struct qcom_flash_led, flash);
@@ -910,8 +1656,9 @@ static int qcom_flash_parse_led_dt(struct device *dev,
 		return rc;
 	}
 
-	if (current_ua == 0) {
-		dev_err(dev, "led-max-microamp shouldn't be 0\n");
+	if (current_ua < flash_data->torch_ires_ua * led->chan_count) {
+		dev_err(dev, "led-max-microamp %u below minimum %u\n",
+			current_ua, flash_data->torch_ires_ua * led->chan_count);
 		return -EINVAL;
 	}
 
@@ -934,6 +1681,12 @@ static int qcom_flash_parse_led_dt(struct device *dev,
 			return rc;
 		}
 
+		if (current_ua < FLASH_IRES_UA * led->chan_count) {
+			dev_err(dev, "flash-max-microamp %u below minimum %u\n",
+				current_ua, FLASH_IRES_UA * led->chan_count);
+			return -EINVAL;
+		}
+
 		current_ua = min_t(u32, current_ua,
 				   flash_data->max_flash_current_ua * led->chan_count);
 		current_ua = min_t(u32, current_ua, flash_data->max_total_current_ua);
@@ -947,6 +1700,11 @@ static int qcom_flash_parse_led_dt(struct device *dev,
 		led->max_flash_current_ua = current_ua;
 		led->flash_current_ua = brightness->val;
 
+		flash_data->max_flash_curr_reg =
+			max_t(u8, flash_data->max_flash_curr_reg,
+			      qcom_flash_2ch_ua_to_reg(current_ua / led->chan_count,
+						       FLASH_2CH_MAX_LEVEL));
+
 		rc = fwnode_property_read_u32(node, "flash-max-timeout-us", &timeout_us);
 		if (rc < 0) {
 			dev_err(dev, "Failed to read flash-max-timeout-us property, rc=%d\n",
@@ -954,6 +1712,12 @@ static int qcom_flash_parse_led_dt(struct device *dev,
 			return rc;
 		}
 
+		if (timeout_us < FLASH_TIMEOUT_STEP_US) {
+			dev_err(dev, "flash-max-timeout-us %u below minimum %u\n",
+				timeout_us, FLASH_TIMEOUT_STEP_US);
+			return -EINVAL;
+		}
+
 		timeout_us = min_t(u32, timeout_us, FLASH_TIMEOUT_MAX_US);
 
 		/* Initialize flash class LED device timeout settings */
@@ -1054,7 +1818,17 @@ static int qcom_flash_led_probe(struct platform_device *pdev)
 		return rc;
 	}
 
-	if (val == FLASH_SUBTYPE_3CH_PM8150_VAL) {
+	if (val == FLASH_SUBTYPE_2CH_PMI8950_VAL) {
+		regs = NULL;
+		flash_data->hw_type = QCOM_FLASH_2CH;
+		flash_data->max_channels = 2;
+		flash_data->hw_ops = &qcom_flash_2ch_ops;
+		flash_data->torch_ires_ua = FLASH_IRES_UA;
+		flash_data->max_flash_current_ua = FLASH_2CH_CURRENT_MAX_UA;
+		flash_data->max_torch_current_ua = FLASH_2CH_TORCH_CURRENT_MAX_UA;
+		flash_data->max_total_current_ua = FLASH_TOTAL_CURRENT_MAX_UA;
+		flash_data->flash_faults = LED_FAULT_TIMEOUT;
+	} else if (val == FLASH_SUBTYPE_3CH_PM8150_VAL) {
 		flash_data->hw_type = QCOM_MVFLASH_3CH;
 		flash_data->max_channels = 3;
 		regs = devm_kmemdup(dev, mvflash_3ch_regs, sizeof(mvflash_3ch_regs),
@@ -1088,17 +1862,20 @@ static int qcom_flash_led_probe(struct platform_device *pdev)
 		return -ENODEV;
 	}
 
-	qcom_mvflash_setup(flash_data);
+	if (regs) {
+		qcom_mvflash_setup(flash_data);
 
-	for (i = 0; i < REG_MAX_COUNT; i++)
-		regs[i].reg += reg_base;
+		for (i = 0; i < REG_MAX_COUNT; i++)
+			regs[i].reg += reg_base;
 
-	rc = devm_regmap_field_bulk_alloc(dev, regmap, flash_data->r_fields, regs, REG_MAX_COUNT);
-	if (rc < 0) {
-		dev_err(dev, "Failed to allocate regmap field, rc=%d\n", rc);
-		return rc;
+		rc = devm_regmap_field_bulk_alloc(dev, regmap, flash_data->r_fields,
+						  regs, REG_MAX_COUNT);
+		if (rc < 0) {
+			dev_err(dev, "Failed to allocate regmap field, rc=%d\n", rc);
+			return rc;
+		}
+		devm_kfree(dev, regs); /* devm_regmap_field_bulk_alloc() makes copies */
 	}
-	devm_kfree(dev, regs); /* devm_regmap_field_bulk_alloc() makes copies */
 
 	platform_set_drvdata(pdev, flash_data);
 

-- 
2.56.1

