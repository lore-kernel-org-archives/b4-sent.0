From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:49:42 +0000
Subject: [PATCH v5 3/4] dt-bindings: clock: exynos7: Add MCT, AUD UART and
 SRAM clock IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-exynos7-peric-mct-aud-v5-3-7487c87b6e8a@gmail.com>
References: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
In-Reply-To: <20261226-clk-exynos7-peric-mct-aud-v5-0-7487c87b6e8a@gmail.com>
To: krzk@kernel.org, conor+dt@kernel.org, s.nawrocki@samsung.com, 
 peter.griffin@linaro.org, cw00.choi@samsung.com, bmasney+clk@redhat.com, 
 robh@kernel.org, sboyd@kernel.org, jbrunet+clk@baylibre.com
Cc: linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285779; l=995;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=m1hH5btnz/8KYcA5Oke1zFbyskQIL+zPqsH43wnHEN8=;
 b=3aqTXHQ8qmFkTUbyIU1dBjMARR+7C7EJrLmJoxFFyvdNkuUgLo8DdTYC/4GM6rAa2vwDtPMtd
 +Gj+2lxe2Y7C+sy7VzRDVrHWeJewa9Fnl3WodrdFDDSRf4vv3Xu7GU5
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Append identifiers for the PERIS MCT gate, the AUD UART bus and serial
clocks and the audio SRAM controller. LPASS needs the SRAM clock
alongside the existing audio DMA clock for reset.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
Acked-by: Conor Dooley <conor.dooley@microchip.com>
---
 include/dt-bindings/clock/exynos7-clk.h | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/include/dt-bindings/clock/exynos7-clk.h b/include/dt-bindings/clock/exynos7-clk.h
index fd13247..9be7716 100644
--- a/include/dt-bindings/clock/exynos7-clk.h
+++ b/include/dt-bindings/clock/exynos7-clk.h
@@ -119,6 +119,7 @@
 #define PCLK_WDT			3
 #define PCLK_TMU			4
 #define SCLK_TMU			5
+#define PCLK_MCT			6
 
 /* FSYS0 */
 #define ACLK_MMC2			1
@@ -190,5 +191,8 @@
 #define PCLK_I2S			3
 #define PCLK_PCM			4
 #define ACLK_ADMA			5
+#define PCLK_UART			6
+#define SCLK_UART			7
+#define ACLK_SRAMC			8
 
 #endif /* _DT_BINDINGS_CLOCK_EXYNOS7_H */

-- 
2.98.0

