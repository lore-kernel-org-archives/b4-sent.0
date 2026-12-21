From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Mon, 21 Dec 2026 00:34:52 +0000
Subject: [PATCH v3 3/4] dt-bindings: clock: exynos7: Add MCT, AUD UART and
 SRAM clock IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-clk-exynos7-peric-mct-aud-v3-3-b3c769a3b702@gmail.com>
References: <20261221-clk-exynos7-peric-mct-aud-v3-0-b3c769a3b702@gmail.com>
In-Reply-To: <20261221-clk-exynos7-peric-mct-aud-v3-0-b3c769a3b702@gmail.com>
To: jbrunet+clk@baylibre.com, sboyd@kernel.org, s.nawrocki@samsung.com, 
 bmasney+clk@redhat.com, robh@kernel.org, peter.griffin@linaro.org, 
 krzk@kernel.org, cw00.choi@samsung.com, conor+dt@kernel.org
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, alim.akhtar@samsung.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813290; l=1127;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=2FtXNQG/gbPCcC+mctetdJWB+irNQ9dpmYYxFp7oyow=;
 b=laq0PC5ZdNjkgOR/P6g3OHpnrb8dVMmjXqjaNLQvkwtW4pWuVCDYw9lmWM1q4NH0JxI9OttLS
 TzIT2njMtN0B2WOEOPOIfTkNkIMevJEl7I8sfZ69VrRZgJPN5/F6ObL
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Append identifiers for the PERIS MCT gate, the AUD UART bus and serial
clocks and the audio SRAM controller. LPASS needs the SRAM clock
alongside the existing audio DMA clock for reset. Keep all previously
published IDs unchanged.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 include/dt-bindings/clock/exynos7-clk.h | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/include/dt-bindings/clock/exynos7-clk.h b/include/dt-bindings/clock/exynos7-clk.h
index fce33c7..630c32c 100644
--- a/include/dt-bindings/clock/exynos7-clk.h
+++ b/include/dt-bindings/clock/exynos7-clk.h
@@ -125,6 +125,8 @@
 #define PCLK_WDT			3
 #define PCLK_TMU			4
 #define SCLK_TMU			5
+#define PCLK_MCT			6
+/* Legacy count retained for source compatibility. */
 #define PERIS_NR_CLK			6
 
 /* FSYS0 */
@@ -200,5 +202,9 @@
 #define PCLK_I2S			3
 #define PCLK_PCM			4
 #define ACLK_ADMA			5
+#define PCLK_UART			6
+#define SCLK_UART			7
+#define ACLK_SRAMC			8
+/* Legacy count retained for source compatibility. */
 #define AUD_NR_CLK			6
 #endif /* _DT_BINDINGS_CLOCK_EXYNOS7_H */

-- 
2.56.1

