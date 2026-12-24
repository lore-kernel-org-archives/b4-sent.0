From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 05:02:19 +0800
Subject: [PATCH] regulator: rk808: Use write-masked is_enabled for RK806
 LDOs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-rk806-ldo-is-enabled-v1-1-87e33e2ce3be@vip.qq.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM0QrCMAxFf2Xk2UBX1iH+iviQtpmLzk6SKcLYv
 7vq47ncc1YwVmGDU7OC8ltM5rJDe2ggjVSujJJ3Bu9833ofMHao96PrccoziiEXihNn5C65RC6
 FkAfY7afyIJ9f+Xz5s73ijdNSc/URyRijUkljnR5kCyts2xcDLmQGlAAAAA==
X-Change-ID: 20261225-b4-rk806-ldo-is-enabled-e4c0ca0c55df
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Shengfei Xu <xsf@rock-chips.com>, Heiko Stuebner <heiko@sntech.de>, 
 linux-kernel@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, stable@vger.kernel.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798146139; l=4037;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=k942xcHDGKzido7eW6jPyvphRNmGo0LjfWodZZjbk68=;
 b=+ooppXBkeiE+2pkyIoYvtm7fh9zI2v0F/W45K76YN4RcxMPDfhL2BjcQEpzTSWFV1MqEswKS3
 JTop9HQ6tgKBEhJs4v+Gn07ta1GOPgpAUGpDHqwTjAsQDHIBgLeaokF
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All RK806 regulators (DCDC1-10, NLDO1-5, and PLDO1-6) use write-masked
enable registers (RK806_POWER_EN0..5), where bits [7:4] are
self-clearing write-enable mask bits that always read back as zero and
bits [3:0] hold the enable state. Because RK806_POWER_EN0..5 are marked
volatile in the RK806 regmap and RK806_REGULATOR() sets both
enable_mask and enable_val to BIT(ctrl_bit) | BIT(4 + ctrl_bit),
regulator_is_enabled_regmap() compares (val & enable_mask) against
enable_val and unconditionally returns 0.

While rk806_ops_dcdc already uses rk8xx_is_enabled_wmsk_regmap(), both
rk806_ops_nldo and rk806_ops_pldo were wired to
regulator_is_enabled_regmap(). As a result, all RK806 NLDO and PLDO
regulators always report disabled, which also causes the regulator core
to skip voltage ramp settling delays in _regulator_do_set_voltage(),
bypass unused-regulator cleanup in regulator_late_cleanup(), and return
0 from regulator_is_enabled().

Switch rk806_ops_nldo and rk806_ops_pldo to
rk8xx_is_enabled_wmsk_regmap() to match rk806_ops_dcdc.

Fixes: f991a220a447 ("regulator: rk808: add rk806 support")
Cc: stable@vger.kernel.org
Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
Testing (Cool Pi CM5 GenBook RK3588, 7.3.10-edge-reg23 carrying this
patch and the orthogonal suspend_*_state sysfs fix, 2 boots:
initial boot + warm reboot, sampled past 30s regulator_late_cleanup):
- Static / compile:
  * make ARCH=arm64 W=1 drivers/regulator/rk808-regulator.o: 0 warnings.
  * scripts/checkpatch.pl --strict: 0 errors, 0 warnings, 0 checks.
- RED (unpatched 7.3.10-edge, stock DTB):
  * All 10/10 RK806 DCDCs (dcdc-reg1..10) report state=enabled.
  * All 11/11 RK806 LDOs (nldo-reg1..5, pldo-reg1..6) erroneously
    report state=disabled despite regulator-always-on and active users.
- GREEN (patched 7.3.10-edge-reg23, Boot 1 + Warm Reboot 2):
  * All 11/11 RK806 LDOs (nldo-reg1..5: vdd_0v75_s3, vdd_ddr_pll_s0,
    avdd_0v75_s0, vdd_0v85_s0, vdd_0v75_s0; pldo-reg1..6: avcc_1v8_s0,
    vcc_1v8_s0, avdd_1v2_s0, vcc_3v3_s0, vccio_sd_s0, pldo6_s3) flip
    disabled -> enabled on both boots; all 10/10 DCDCs remain enabled.
  * Zero unexpected regulator_late_cleanup() disables (all 11 RK806
    LDOs declare regulator-always-on in rk3588-coolpi-cm5.dtsi).
  * Full subsystem non-regression sweep across both boots (Wi-Fi,
    Bluetooth, NVMe, eMMC, eDP/backlight PWM, Panthor GPU/panvk,
    ES8316 audio, i2c-hid touchpad, cw2015 battery, dc-charger, lid
    GPIO, USB hubs): 0 regressions, 0 failed units, 0 Oops/BUG/SError.

Tool-assisted development disclosure (per
Documentation/process/generated-content.rst):
- Root-cause audit, patch authoring, static/compile validation, and
  live RK3588 hardware-in-the-loop verification: Antigravity CLI
  (Gemini Neon).
- Independent adversarial bit-mask, code, and raw HIL log audit:
  Antigravity CLI (Gemini Carbon, High).
---
 drivers/regulator/rk808-regulator.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/regulator/rk808-regulator.c b/drivers/regulator/rk808-regulator.c
index 3e51a758c..f4a7b0415 100644
--- a/drivers/regulator/rk808-regulator.c
+++ b/drivers/regulator/rk808-regulator.c
@@ -975,7 +975,7 @@ static const struct regulator_ops rk806_ops_nldo = {
 
 	.enable			= regulator_enable_regmap,
 	.disable		= regulator_disable_regmap,
-	.is_enabled		= regulator_is_enabled_regmap,
+	.is_enabled		= rk8xx_is_enabled_wmsk_regmap,
 
 	.set_ramp_delay		= regulator_set_ramp_delay_regmap,
 
@@ -994,7 +994,7 @@ static const struct regulator_ops rk806_ops_pldo = {
 
 	.enable			= regulator_enable_regmap,
 	.disable		= regulator_disable_regmap,
-	.is_enabled		= regulator_is_enabled_regmap,
+	.is_enabled		= rk8xx_is_enabled_wmsk_regmap,
 
 	.set_ramp_delay		= regulator_set_ramp_delay_regmap,
 

---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261225-b4-rk806-ldo-is-enabled-e4c0ca0c55df

Best regards,
--  
Ruiqi Liu <Pnut@vip.qq.com>

