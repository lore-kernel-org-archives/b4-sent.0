From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Wed, 23 Dec 2026 11:55:33 -0800
Subject: [PATCH 1/8] ARM: tegra: clock: fix the Tegra20 and Tegra30 PLLM
 register layout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-tegra-lp0-v1-1-635d7889fcad@proton.me>
References: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
In-Reply-To: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3767;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=cyy4M37RVJUp7h150teIZduVh/TqrBeGddC+L4rqMx0=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66qXvzZ+a3PeXC9Ntbzx3Sfuj6sqdWrL9lmv/58XPd
 t3/uaK4o5SFQYyLQVZMkYW1wTB1/gm2gEL9eYdg5rAygQxh4OIUgIk8fc3IcGOz/j9W+Xnx0o+a
 /5xgml2hqb38u93Lt5dP9tx+xZsbHsLIsPuDvFeM1va+5X+apjrdds5XW/ZbY57w111fugLnrVS
 +zgAA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Tegra20 and Tegra30 PLLM entries of tegra_pll_info_table do not
match the registers. According to the Tegra20 and Tegra30 TRMs
(6.5.25, 6.5.27), PLLM_BASE has DIVM in bits 4:0, DIVN in bits 17:8
and DIVP in bits 22:20, and PLLM_MISC has LOCK_ENABLE in bit 18, CPCON
in bits 11:8 and LFCON in bits 7:4, the same layout as PLLP. The table
entries instead read CPCON from bits 2:1 and LFCON from bit 0 of
PLLM_MISC, and ignore DIVP.

On Tegra20, warmboot_save_sdram_params() uses clock_ll_read_pll() to
save the PLLM settings in PMC SCRATCH2, from which the boot ROM restarts
PLLM on LP0 exit, before it brings SDRAM out of self-refresh. On a
Motorola Atrix 4G, the stock bootloader stores CPCON = 8 there, while
U-Boot stores CPCON = 0.

Use the TRM layout for both. Before commit 722e000ccd72 ("Tegra: PLL: use
per-SoC pllinfo table instead of PLL_DIVM/N/P, etc."), CPCON and LFCON
were read from bits 11:8 and 7:4 for all PLLs.

Fixes: 722e000ccd72 ("Tegra: PLL: use per-SoC pllinfo table instead of PLL_DIVM/N/P, etc.")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 arch/arm/mach-tegra/tegra20/clock.c | 4 ++--
 arch/arm/mach-tegra/tegra30/clock.c | 4 ++--
 2 files changed, 4 insertions(+), 4 deletions(-)

diff --git a/arch/arm/mach-tegra/tegra20/clock.c b/arch/arm/mach-tegra/tegra20/clock.c
index 6af20e9c7..4c0436398 100644
--- a/arch/arm/mach-tegra/tegra20/clock.c
+++ b/arch/arm/mach-tegra/tegra20/clock.c
@@ -372,8 +372,8 @@ struct clk_pll_info tegra_pll_info_table[CLOCK_ID_PLL_COUNT] = {
 
 	{ .m_shift = 0, .m_mask = 0xFF, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 20, .p_mask = 0x0F,
 	  .lock_ena = 24, .lock_det = 27, .kcp_shift = 28, .kcp_mask = 3, .kvco_shift = 27, .kvco_mask = 1 },	/* PLLC */
-	{ .m_shift = 0, .m_mask = 0xFF, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 0,  .p_mask = 0,
-	  .lock_ena = 0,  .lock_det = 27, .kcp_shift = 1, .kcp_mask = 3, .kvco_shift = 0, .kvco_mask = 1 },	/* PLLM */
+	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 20, .p_mask = 0x07,
+	  .lock_ena = 18, .lock_det = 27, .kcp_shift = 8, .kcp_mask = 0xF, .kvco_shift = 4, .kvco_mask = 0xF },	/* PLLM */
 	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF, .p_shift = 20, .p_mask = 0x07,
 	  .lock_ena = 18, .lock_det = 27, .kcp_shift = 8, .kcp_mask = 0xF, .kvco_shift = 4, .kvco_mask = 0xF },	/* PLLP */
 	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF, .p_shift = 20, .p_mask = 0x07,
diff --git a/arch/arm/mach-tegra/tegra30/clock.c b/arch/arm/mach-tegra/tegra30/clock.c
index 7d6112792..823325263 100644
--- a/arch/arm/mach-tegra/tegra30/clock.c
+++ b/arch/arm/mach-tegra/tegra30/clock.c
@@ -421,8 +421,8 @@ struct clk_pll_info tegra_pll_info_table[CLOCK_ID_PLL_COUNT] = {
 
 	{ .m_shift = 0, .m_mask = 0xFF, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 20, .p_mask = 0x0F,
 	  .lock_ena = 24, .lock_det = 27, .kcp_shift = 28, .kcp_mask = 3, .kvco_shift = 27, .kvco_mask = 1 },	/* PLLC */
-	{ .m_shift = 0, .m_mask = 0xFF, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 0,  .p_mask = 0,
-	  .lock_ena = 0,  .lock_det = 27, .kcp_shift = 1, .kcp_mask = 3, .kvco_shift = 0, .kvco_mask = 1 },	/* PLLM */
+	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF,  .p_shift = 20, .p_mask = 0x07,
+	  .lock_ena = 18, .lock_det = 27, .kcp_shift = 8, .kcp_mask = 0xF, .kvco_shift = 4, .kvco_mask = 0xF },	/* PLLM */
 	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF, .p_shift = 20, .p_mask = 0x07,
 	  .lock_ena = 18, .lock_det = 27, .kcp_shift = 8, .kcp_mask = 0xF, .kvco_shift = 4, .kvco_mask = 0xF },	/* PLLP */
 	{ .m_shift = 0, .m_mask = 0x1F, .n_shift = 8, .n_mask = 0x3FF, .p_shift = 20, .p_mask = 0x07,

-- 
2.53.0

