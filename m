From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Wed, 23 Dec 2026 11:55:34 -0800
Subject: [PATCH 2/8] ARM: tegra20: warmboot: fix the flow controller
 register writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-tegra-lp0-v1-2-635d7889fcad@proton.me>
References: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
In-Reply-To: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1691;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=aO2lxf8/dalO9f02cyx50eeJ746CWa0JK2/dRrJvrHA=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66qUPTdSmh28Q2PpIVjluquyb0+9Yn67//8M5ocvq0
 dRAWfGGjlIWBjEuBlkxRRbWBsPU+SfYAgr15x2CmcPKBDKEgYtTACYi84qR4eOqC/KuD46+0dAy
 PSrNdvzszq/mr9j7GsRf/mnV7wizXc/w39kzyLzCeebnlLq7vVacVoxKsVtiy92+flu/4dU/09L
 VbAA=
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wb_start() passes the values of the flow controller registers to
writel() instead of their addresses:

	writel(0, flow->halt_cpu_events);
	writel(reg, flow->halt_cop_events);

The first one writes 0 to whatever address the CPU halt register
holds, so CPU0 is never explicitly un-halted. The second one, meant to
halt the AVP once the CPU is running, writes to the address held in
the AVP halt register, most likely the 0x41000014 programmed earlier
for the 20 ms halt. That is no register at all, so the AVP never
halts and keeps writing to that address while the CPU resumes.

Take the register addresses, as the Tegra30 code does.

Fixes: 6570438a70f0 ("tegra: Add warmboot implementation")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 arch/arm/mach-tegra/tegra20/warmboot_avp.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/arm/mach-tegra/tegra20/warmboot_avp.c b/arch/arm/mach-tegra/tegra20/warmboot_avp.c
index 65bbe1825..6ac1148fd 100644
--- a/arch/arm/mach-tegra/tegra20/warmboot_avp.c
+++ b/arch/arm/mach-tegra/tegra20/warmboot_avp.c
@@ -192,7 +192,7 @@ void wb_start(void)
 	pllx_base.bypass = 0;
 	writel(pllx_base.word, &clkrst->crc_pll_simple[SIMPLE_PLLX].pll_base);
 
-	writel(0, flow->halt_cpu_events);
+	writel(0, &flow->halt_cpu_events);
 
 	reg = CPU_CMPLX_CPURESET0 | CPU_CMPLX_DBGRESET0 | CPU_CMPLX_DERESET0;
 	writel(reg, &clkrst->crc_cpu_cmplx_clr);
@@ -214,7 +214,7 @@ void wb_start(void)
 	/* avp_halt: */
 avp_halt:
 	reg = EVENT_MODE_STOP | EVENT_JTAG;
-	writel(reg, flow->halt_cop_events);
+	writel(reg, &flow->halt_cop_events);
 	goto avp_halt;
 
 do_reset:

-- 
2.53.0

