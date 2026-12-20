From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:18 +0000
Subject: [PATCH 2/3] dt-bindings: clock: exynos7: Add MCT, AUD UART and
 SRAM clock IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-clk-exynos7-peric-mct-aud-v1-2-a3b2fd8d6c1c@gmail.com>
References: <20261220-clk-exynos7-peric-mct-aud-v1-0-a3b2fd8d6c1c@gmail.com>
In-Reply-To: <20261220-clk-exynos7-peric-mct-aud-v1-0-a3b2fd8d6c1c@gmail.com>
To: krzk@kernel.org, bmasney+clk@redhat.com, sboyd@kernel.org, 
 jbrunet+clk@baylibre.com, s.nawrocki@samsung.com, cw00.choi@samsung.com, 
 robh@kernel.org, peter.griffin@linaro.org, conor+dt@kernel.org
Cc: devicetree@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757516; l=1109;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=XWQ4icKm3O5g0U2shQOwkVxr/HQtkCLoLngD0tiiqXE=;
 b=gBmmJvo3lK7gnxArHNt6pyyb/OVpHNh752xBOg/Ee9nFKHdXt2C1+JXpCUG102D4Kv/HZPxrd
 HT+IfdipmsSDpZ/0UCwbugoi/qpvnjNqpD5zlDmKygRR8qpkP0GFLBL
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
 include/dt-bindings/clock/exynos7-clk.h | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/include/dt-bindings/clock/exynos7-clk.h b/include/dt-bindings/clock/exynos7-clk.h
index fce33c7..4ebc899 100644
--- a/include/dt-bindings/clock/exynos7-clk.h
+++ b/include/dt-bindings/clock/exynos7-clk.h
@@ -125,7 +125,8 @@
 #define PCLK_WDT			3
 #define PCLK_TMU			4
 #define SCLK_TMU			5
-#define PERIS_NR_CLK			6
+#define PCLK_MCT			6
+#define PERIS_NR_CLK			7
 
 /* FSYS0 */
 #define ACLK_MMC2			1
@@ -200,5 +201,8 @@
 #define PCLK_I2S			3
 #define PCLK_PCM			4
 #define ACLK_ADMA			5
-#define AUD_NR_CLK			6
+#define PCLK_UART			6
+#define SCLK_UART			7
+#define ACLK_SRAMC			8
+#define AUD_NR_CLK			9
 #endif /* _DT_BINDINGS_CLOCK_EXYNOS7_H */

-- 
2.56.1

