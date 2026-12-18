From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Thu, 17 Dec 2026 18:46:34 -0800
Subject: [PATCH v2] soc/tegra: pmc: count the Tegra30 LP1 CPU power-good
 time in CLK_M cycles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-tegra-pmc-lp1-cpu-good-time-v2-1-c654a2177d71@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0Jm7RhaAxhX3sOwaMsAY4Q2bSEaw
 t1t8QLmr17y8v4GgTxTgFuxgaeVA9s5gTwVYEY1D4TcJQZZyloIKTHS4BW6yeDLCTRuwcHaDiN
 PhFo09bXUparqHlLBeer5fdQf7Y/Dop9kYk5mY+QQrf8c96vI3n9Pq8C0SppGdcm+qLvzNtr5P
 BG0+75/AQs/4mPYAAAA
X-Change-ID: 20261122-tegra-pmc-lp1-cpu-good-time-b17680b0a56f
To: Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Joseph Lo <josephl@nvidia.com>, 
 Stephen Warren <swarren@nvidia.com>
Cc: linux-tegra@vger.kernel.org, Svyatoslav Ryhel <clamor95@gmail.com>, 
 linux-kernel@vger.kernel.org, Jerome Berclaz <jerome.berclaz@proton.me>, 
 Thierry Reding <treding@nvidia.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=7130;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=U9sBNo8h6H1DaqSL3zbpzTfKst4Jy4T27Ijpc4nPD68=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNkq8/qXVDZ/y94g1caVMeP8jf+dF1amvzZbPlPiTEuV8
 wTDDc6yHaUsDGJcDLJiiiysDYap80+wBRTqzzsEM4eVCWQIAxenAEyEvYPhn+7nlW9XNK+dIfHd
 VmljzscLZg9fqboYcXUY8jbYT4oSP8Twz1zywsTlbJ3frkx+/+5t86++prDQJWt7z68K2b60t5v
 3ICsA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Tegra30, LP1 entry turns the CPU rail off through CPU_PWR_REQ and
switches the system clock to the 32 kHz clock, with an SCLK burst policy
that moves SCLK to CLK_M on the wake-up interrupt (see
tegra30_switch_cpu_to_clk32k()). The PMC counts its timers on its bus
clock, so by the time it counts the CPU power-good delay on LP1 exit it
runs from CLK_M, not from 32 kHz.

tegra_pmc_enter_suspend_mode() converts nvidia,cpu-pwr-good-time with a
32768 Hz rate for LP1. On the Microsoft Surface RT (Tegra 30, CPU rail on
the TPS65911 VDDCTRL, assigned to EN1 = CPU_PWR_REQ with a 0 V sleep
voltage) 2000 us becomes 66 ticks, i.e. a few microseconds at CLK_M
(12 MHz). CPU0 is released long before the rail has ramped up and never
runs. A snapshot of the wake path taken while the system was stuck showed
the RTC interrupt pending and enabled in the LIC, SCLK in the IRQ burst
state and the flow controller out of the halt state, but the CPU0
partition still off and the CPU reset handler never reached.

Add a PMC SoC flag for this and set it for Tegra30, where the PMC then
uses the CLK_M rate for the power-good timer in LP1. The power-off timer
keeps the 32 kHz rate, since it runs before the wake-up. On boards whose
CPU rail stays on in LP1 this only lengthens the power-good wait to the
intended time.

Tegra20 is not affected: tegra20_switch_cpu_to_clk32k() leaves SCLK at
32 kHz until CPU0 runs again, so 32768 Hz stays right there. Tegra114 and
Tegra124 share the Tegra30 LP1 code and probably need the same flag, but
this was not tested on them, so they are left unchanged.

Tested on a Surface RT with a 7.3.1-based kernel (libre-tegra tree) and
nvidia,suspend-mode = <1>: CPUPWRGOOD_TIMER now reads 24000 instead of
66, and LP1 suspend/resume works (20 of 20 cycles in one boot, woken by
the RTC, the power button and the Windows button; resume takes about
0.3 s). Mainline does not have a Surface RT device tree yet.

The problem was investigated, and this change and its description written,
with the help of an AI coding assistant; I reviewed the change and
tested it on my device as described above.

Fixes: 9c65b8463f41 ("ARM: tegra: Use clk_m CPU on Tegra124 LP1 resume")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
Found while getting LP1 suspend to work on a Microsoft Surface RT
(libre-tegra kernel tree, https://codeberg.org/libre-tegra/linux/pulls/10).
The Surface RT device tree is not in mainline yet; the maintainer of that
tree suggested sending this fix here.
---
Changes in v2:
- Limit the change to Tegra30 with a PMC SoC flag: Tegra20 keeps SCLK
  at 32 kHz until CPU0 runs, so v1 would have stretched its LP1
  power-good wait to seconds (Sashiko review).
- Fixes: 9c65b8463f41, which added the SCLK burst to CLK_M, instead of
  95872f427eca (Sashiko review).
- Look up CLK_M only on ARM, the only user (Sashiko review).
- Split a multiple assignment (checkpatch --strict).
- Link to v1: https://patch.msgid.link/20261122-tegra-pmc-lp1-cpu-good-time-v1-1-152c7ad6113a@proton.me

To: Thierry Reding <thierry.reding@kernel.org>
To: Jonathan Hunter <jonathanh@nvidia.com>
To: Stephen Warren <swarren@nvidia.com>
Cc: Thierry Reding <treding@nvidia.com>
Cc: linux-tegra@vger.kernel.org
---
 drivers/soc/tegra/pmc.c | 39 ++++++++++++++++++++++++++++++++++++---
 1 file changed, 36 insertions(+), 3 deletions(-)

diff --git a/drivers/soc/tegra/pmc.c b/drivers/soc/tegra/pmc.c
index 721e9596b07d..fa2ee129fbba 100644
--- a/drivers/soc/tegra/pmc.c
+++ b/drivers/soc/tegra/pmc.c
@@ -419,6 +419,12 @@ struct tegra_pmc_soc {
 	bool has_usb_sleepwalk;
 	bool supports_core_domain;
 	bool has_single_mmio_aperture;
+
+	/*
+	 * The wake-up interrupt bursts SCLK, and with it the PMC clock, from
+	 * 32 kHz to CLK_M before the PMC counts the LP1 CPU power-good time.
+	 */
+	bool lp1_wakes_on_clk_m;
 };
 
 /**
@@ -432,6 +438,7 @@ struct tegra_pmc_soc {
  * @soc: pointer to SoC data structure
  * @tz_only: flag specifying if the PMC can only be accessed via TrustZone
  * @rate: currently configured rate of pclk
+ * @clk_m_rate: rate of CLK_M, if it clocks the PMC on LP1 exit
  * @suspend_mode: lowest suspend mode available
  * @cpu_good_time: CPU power good time (in microseconds)
  * @cpu_off_time: CPU power off time (in microsecends)
@@ -474,6 +481,7 @@ struct tegra_pmc {
 	bool tz_only;
 
 	unsigned long rate;
+	unsigned long clk_m_rate;
 
 	enum tegra_suspend_mode suspend_mode;
 	u32 cpu_good_time;
@@ -3139,6 +3147,16 @@ static int tegra_pmc_probe(struct platform_device *pdev)
 		pmc->rate = clk_get_rate(pmc->clk);
 	}
 
+	if (IS_ENABLED(CONFIG_ARM) && IS_ENABLED(CONFIG_PM_SLEEP) &&
+	    pmc->soc->lp1_wakes_on_clk_m) {
+		struct clk *clk_m = clk_get_sys(NULL, "clk_m");
+
+		if (!IS_ERR(clk_m)) {
+			pmc->clk_m_rate = clk_get_rate(clk_m);
+			clk_put(clk_m);
+		}
+	}
+
 	err = tegra_pmc_init(pmc);
 	if (err < 0) {
 		dev_err(&pdev->dev, "failed to initialize PMC: %d\n", err);
@@ -3168,6 +3186,7 @@ static int tegra_pmc_probe(struct platform_device *pdev)
 #if defined(CONFIG_ARM)
 	mutex_lock(&early_pmc->powergates_lock);
 	early_pmc->rate = pmc->rate;
+	early_pmc->clk_m_rate = pmc->clk_m_rate;
 	iounmap(early_pmc->base);
 	early_pmc->base = pmc->base;
 	mutex_unlock(&early_pmc->powergates_lock);
@@ -3525,6 +3544,7 @@ static const struct tegra_pmc_soc tegra30_pmc_soc = {
 	.has_blink_output = true,
 	.has_usb_sleepwalk = true,
 	.has_single_mmio_aperture = true,
+	.lp1_wakes_on_clk_m = true,
 };
 
 static const char * const tegra114_powergates[] = {
@@ -5141,27 +5161,40 @@ void tegra_pmc_set_suspend_mode(enum tegra_suspend_mode mode)
 
 void tegra_pmc_enter_suspend_mode(enum tegra_suspend_mode mode)
 {
-	unsigned long long rate = 0;
+	unsigned long long rate = 0, good_rate = 0;
 	u64 ticks;
 	u32 value;
 
 	switch (mode) {
 	case TEGRA_SUSPEND_LP1:
+		/*
+		 * The CPU rail is switched off at 32 kHz. On Tegra30 the
+		 * wake-up interrupt bursts SCLK (and with it the PMC clock)
+		 * to CLK_M before the PMC counts the CPU power-good time, see
+		 * the SCLK burst policy set up by
+		 * tegra30_switch_cpu_to_clk32k(). Count that time in CLK_M
+		 * cycles there, so that the CPU rail has ramped up before
+		 * CPU0 is released. clk_m_rate is 0 on other SoCs.
+		 */
 		rate = 32768;
+		good_rate = early_pmc->clk_m_rate ?: rate;
 		break;
 
 	case TEGRA_SUSPEND_LP2:
 		rate = early_pmc->rate;
+		good_rate = rate;
 		break;
 
 	default:
 		break;
 	}
 
-	if (WARN_ON_ONCE(rate == 0))
+	if (WARN_ON_ONCE(rate == 0)) {
 		rate = 100000000;
+		good_rate = rate;
+	}
 
-	ticks = early_pmc->cpu_good_time * rate + USEC_PER_SEC - 1;
+	ticks = early_pmc->cpu_good_time * good_rate + USEC_PER_SEC - 1;
 	do_div(ticks, USEC_PER_SEC);
 	tegra_pmc_writel(early_pmc, ticks, PMC_CPUPWRGOOD_TIMER);
 

---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261122-tegra-pmc-lp1-cpu-good-time-b17680b0a56f

Best regards,
--  
Jerome Berclaz <jerome.berclaz@proton.me>

