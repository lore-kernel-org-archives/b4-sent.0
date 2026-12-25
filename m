From: Chuan Liu <chuan.liu@amlogic.com>
Date: Fri, 25 Dec 2026 16:21:24 +0800
Subject: [PATCH] pwm: amlogic: Avoid changing clock rate of enabled PWM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-pwm_avoid_changing_clk_rate-v1-1-d762b8e29abb@amlogic.com>
X-B4-Tracking: v=1; b=H4sIAIMnLmsC/x3M0QqDMAxA0V+RPFtoMlbBXxEpQaMGtUo73KD47
 ys+Hi7cDEmiSoK2yhDl0qRHKMC6gmHhMIvRsRjIkkOitzm/u+fr0NE/XcPsh231kT9iGsvI8iK
 0DqEcziiT/p5719/3H1WV0A9tAAAA
To: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-pwm@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Junyi Zhao <junyi.zhao@amlogic.com>, Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798186906; l=5180;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=e+x9RM20afgS5RoorQ43JatLZT8uSh6fukRPnGoT9wg=;
 b=5kEITyFnI5z2xigmyVLV4m3dbPblMIvaa5+P7iQzrx43vGByi7zj3zEVmYERAUr+ncXBMazcJ
 23XwFfXYWaLDybzT29DBzMxX737FyyVGHrsX+EcxjQvonqQW2M919l/
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic PWM driver may change the input clock rate when configuring a
channel that is already enabled.

This can disturb a PWM output that was configured by the bootloader and
is still driving a consumer, such as a pwm-regulator.

Use the current input clock rate when calculating the parameters for an
enabled channel, and avoid changing its clock rate when applying an
enabled state. Preserve the clock-rate setup needed for the special
inverted-disabled state.

Signed-off-by: Junyi Zhao <junyi.zhao@amlogic.com>
Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
The Amlogic PWM driver unconditionally calls clk_set_rate() when
configuring a PWM channel, even if the channel is already enabled.

This can cause unexpected changes to the PWM output waveform when Linux
takes over a PWM channel that was configured and enabled by the
bootloader.

A typical example is pwm-regulator with regulator-boot-on and
regulator-always-on. During initialization, pwm-regulator may apply a
new PWM state while the PWM is already driving the regulator output.

Changing the input clock rate in this situation can cause voltage
fluctuations. This is particularly critical when the regulator supplies
the CPU, as it may lead to system instability or even a system crash.

This patch checks the hardware enable state before changing the input
clock rate. For an already enabled PWM channel, the current input clock
rate is used to calculate the PWM parameters, and the clock rate is left
unchanged.

The existing clock configuration behavior is retained for disabled
channels, including the special inverted-disabled state.
---
 drivers/pwm/pwm-meson.c | 47 ++++++++++++++++++++++++++++++++++++-----------
 1 file changed, 36 insertions(+), 11 deletions(-)

diff --git a/drivers/pwm/pwm-meson.c b/drivers/pwm/pwm-meson.c
index 20e6cd07127c..8b673caea8c1 100644
--- a/drivers/pwm/pwm-meson.c
+++ b/drivers/pwm/pwm-meson.c
@@ -156,6 +156,22 @@ static void meson_pwm_free(struct pwm_chip *chip, struct pwm_device *pwm)
 	clk_disable_unprepare(channel->clk);
 }
 
+static bool meson_pwm_is_enabled(struct pwm_chip *chip, struct pwm_device *pwm)
+{
+	struct meson_pwm *meson = to_meson_pwm(chip);
+	struct meson_pwm_channel_data *channel_data;
+	unsigned long flags;
+	u32 value;
+
+	channel_data = &meson_pwm_per_channel_data[pwm->hwpwm];
+
+	spin_lock_irqsave(&meson->lock, flags);
+	value = readl(meson->base + REG_MISC_AB);
+	spin_unlock_irqrestore(&meson->lock, flags);
+
+	return value & channel_data->pwm_en_mask;
+}
+
 static int meson_pwm_calc(struct pwm_chip *chip, struct pwm_device *pwm,
 			  const struct pwm_state *state)
 {
@@ -177,14 +193,19 @@ static int meson_pwm_calc(struct pwm_chip *chip, struct pwm_device *pwm,
 	if (state->polarity == PWM_POLARITY_INVERSED && !meson->data->has_polarity)
 		duty = period - duty;
 
-	freq = div64_u64(NSEC_PER_SEC * 0xffffULL, period);
-	if (freq > ULONG_MAX)
-		freq = ULONG_MAX;
+	if (meson_pwm_is_enabled(chip, pwm)) {
+		fin_freq = clk_get_rate(channel->clk);
+	} else {
+		freq = div64_u64(NSEC_PER_SEC * 0xffffULL, period);
+		if (freq > ULONG_MAX)
+			freq = ULONG_MAX;
+
+		fin_freq = clk_round_rate(channel->clk, freq);
+	}
 
-	fin_freq = clk_round_rate(channel->clk, freq);
 	if (fin_freq <= 0) {
 		dev_err(pwmchip_parent(chip),
-			"invalid source clock frequency %llu\n", freq);
+			"invalid source clock frequency %lu\n", fin_freq);
 		return fin_freq ? fin_freq : -EINVAL;
 	}
 
@@ -221,7 +242,8 @@ static int meson_pwm_calc(struct pwm_chip *chip, struct pwm_device *pwm,
 	return 0;
 }
 
-static void meson_pwm_enable(struct pwm_chip *chip, struct pwm_device *pwm)
+static void meson_pwm_enable(struct pwm_chip *chip, struct pwm_device *pwm,
+			     bool force_rate)
 {
 	struct meson_pwm *meson = to_meson_pwm(chip);
 	struct meson_pwm_channel *channel = &meson->channels[pwm->hwpwm];
@@ -232,9 +254,12 @@ static void meson_pwm_enable(struct pwm_chip *chip, struct pwm_device *pwm)
 
 	channel_data = &meson_pwm_per_channel_data[pwm->hwpwm];
 
-	err = clk_set_rate(channel->clk, channel->rate);
-	if (err)
-		dev_err(pwmchip_parent(chip), "setting clock rate failed\n");
+	if (force_rate || !meson_pwm_is_enabled(chip, pwm)) {
+		err = clk_set_rate(channel->clk, channel->rate);
+		if (err)
+			dev_err(pwmchip_parent(chip),
+				"setting clock rate failed\n");
+	}
 
 	spin_lock_irqsave(&meson->lock, flags);
 
@@ -316,7 +341,7 @@ static int meson_pwm_apply(struct pwm_chip *chip, struct pwm_device *pwm,
 			channel->lo = 0;
 			channel->constant = true;
 
-			meson_pwm_enable(chip, pwm);
+			meson_pwm_enable(chip, pwm, true);
 		} else {
 			meson_pwm_disable(chip, pwm);
 		}
@@ -325,7 +350,7 @@ static int meson_pwm_apply(struct pwm_chip *chip, struct pwm_device *pwm,
 		if (err < 0)
 			return err;
 
-		meson_pwm_enable(chip, pwm);
+		meson_pwm_enable(chip, pwm, false);
 	}
 
 	return 0;

---
base-commit: 706f2c822c2e65b77d2be43618f8ad38e89ae495
change-id: 20261225-pwm_avoid_changing_clk_rate-70a1ae321061

Best regards,
-- 
Chuan Liu <chuan.liu@amlogic.com>

