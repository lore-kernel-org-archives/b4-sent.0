From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 14:54:03 +0000
Subject: [PATCH v2 2/3] dt-bindings: clock: exynos7: Add MCT, AUD UART and
 SRAM clock IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-clk-exynos7-peric-mct-aud-v2-2-391eae0b2f32@gmail.com>
References: <20261220-clk-exynos7-peric-mct-aud-v2-0-391eae0b2f32@gmail.com>
In-Reply-To: <20261220-clk-exynos7-peric-mct-aud-v2-0-391eae0b2f32@gmail.com>
To: cw00.choi@samsung.com, krzk@kernel.org, sboyd@kernel.org, 
 s.nawrocki@samsung.com, conor+dt@kernel.org, bmasney+clk@redhat.com, 
 jbrunet+clk@baylibre.com, robh@kernel.org, peter.griffin@linaro.org
Cc: devicetree@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-samsung-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-clk@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778441; l=1127;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=2FtXNQG/gbPCcC+mctetdJWB+irNQ9dpmYYxFp7oyow=;
 b=Kr4UqQGZFuWiEb6jr1Zbmp8L9JZxSw6RKSwbqOonKwe+QGRuy0twX0cE5Ccd+olOjMacDMbak
 StndGtnP6B8C2wcZyhsyoc0SytXxV4GGvz0ZIO8aVPEqRHuylwfDkcH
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

