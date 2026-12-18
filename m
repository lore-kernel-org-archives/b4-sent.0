From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Fri, 18 Dec 2026 15:22:18 +0000
Subject: [PATCH] clk: samsung: clkout: add Exynos7 PMU support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-clk-exynos-clkout-exynos7-v1-1-eb5dbdfc632a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ML3eScbN3Uisq8/GIQM7+0BMoz101MsTBNMjVMNjVNNlUC6i8oSk3
 LrACbHR0L4ReXJmWlJpeADFSqrQUAUWRo4n0AAAA=
X-Change-ID: 20261218-clk-exynos-clkout-exynos7-ad85b51c55c5
To: krzk@kernel.org, jbrunet+clk@baylibre.com, bmasney+clk@redhat.com, 
 sboyd@kernel.org, cw00.choi@samsung.com, peter.griffin@linaro.org, 
 s.nawrocki@samsung.com
Cc: linux-kernel@vger.kernel.org, linux-clk@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607338; l=1440;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=gohrnP45TeZ3odlT5CYeyBcdnUGG9JlRKG89miARfFA=;
 b=nF+SwMHVooqKfbnl74YkpiH0Mysxrfxs7qhhEjnNSRobTLyjKJsWO7eBXN/RESqhZ+Z1zKu09
 GLGtyYj6KZwDV2RGC3fU1j8/wIRkGNxG0Zwf1nsyO+krMFmUa9JmxDs
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Exynos7 PMU (samsung,exynos7-pmu) uses the same PMU_DEBUG register
offset (0x0a00), disable bit (bit 0), and 5-bit CLKOUT mux field
(bits 12:8) as Exynos5 SoCs. The Exynos PMU driver already instantiates
the "exynos-clkout" MFD child device for samsung,exynos7-pmu, and the
exynos-pmu binding already allows clkout0..31 inputs.

Add the "samsung,exynos7-pmu" match entry using exynos_clkout_exynos5
so Exynos7 boards can expose XCLKOUT (such as the 24 MHz audio codec
MCLK) through the Common Clock Framework instead of poking PMU_DEBUG
directly.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
clk: samsung: clkout: add Exynos7 PMU support
---
 drivers/clk/samsung/clk-exynos-clkout.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/clk/samsung/clk-exynos-clkout.c b/drivers/clk/samsung/clk-exynos-clkout.c
index 2d65f86..0f43aaf 100644
--- a/drivers/clk/samsung/clk-exynos-clkout.c
+++ b/drivers/clk/samsung/clk-exynos-clkout.c
@@ -75,6 +75,9 @@ static const struct of_device_id exynos_clkout_ids[] = {
 	}, {
 		.compatible = "samsung,exynos5433-pmu",
 		.data = &exynos_clkout_exynos5,
+	}, {
+		.compatible = "samsung,exynos7-pmu",
+		.data = &exynos_clkout_exynos5,
 	}, { }
 };
 

---
base-commit: 4e531bbd707b86f361e3049cdd9ce85e95f68999
change-id: 20261218-clk-exynos-clkout-exynos7-ad85b51c55c5

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

