From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:05:34 +0000
Subject: [PATCH 1/4] dt-bindings: clock: exynos7: Add FSYS0 USB host and
 HSIC IDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-phy-samsung-usb2-exynos7420-hsic-v1-1-42e5517ef001@gmail.com>
References: <20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com>
In-Reply-To: <20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com>
To: robh@kernel.org, jbrunet+clk@baylibre.com, krzk+dt@kernel.org, 
 vkoul@kernel.org, sboyd@kernel.org, s.nawrocki@samsung.com, 
 cw00.choi@samsung.com, conor+dt@kernel.org, bmasney+clk@redhat.com, 
 peter.griffin@linaro.org
Cc: neil.armstrong@linaro.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, m.szyprowski@samsung.com, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, mani@kernel.org, 
 linux-phy@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757533; l=1203;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=CjlfSPiu6+60WrEvQxksy31AztFYMaE5XJ2oRYsc2wM=;
 b=v5y8SQYBFASZVDqxM7rZqkA2YLclIhDCqh1w2CLO2+t2o7JAzfYGLAvK5Uo4itzD7kh+ilf7X
 q4OYLUk4ymCALZ5/YX4/sOEcSFHjYeYkDY91JYcp0+fFIuGqyBMFkZa
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Append the HSIC PLL, USB host and bridge gates, both PHY user clocks and
the 48 MHz, 480 MHz and reference outputs. Keep the existing USB3 and
MMC clock indices stable.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 include/dt-bindings/clock/exynos7-clk.h | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/include/dt-bindings/clock/exynos7-clk.h b/include/dt-bindings/clock/exynos7-clk.h
index fce33c7..79fddc2 100644
--- a/include/dt-bindings/clock/exynos7-clk.h
+++ b/include/dt-bindings/clock/exynos7-clk.h
@@ -138,7 +138,18 @@
 #define OSCCLK_PHY_CLKOUT_USB30_PHY		8
 #define ACLK_PDMA0			9
 #define ACLK_PDMA1			10
-#define FSYS0_NR_CLK			11
+/* USB 2.0 host and HSIC */
+#define FOUT_HSIC_PLL			11
+#define ACLK_AHB_USBHS			12
+#define ACLK_AHB2AXI_USBHS		13
+#define ACLK_AXIUS_USBHS_FSYS0X		14
+#define ACLK_USBHOST20			15
+#define PHYCLK_USBHOST20_FREECLK_HSIC1_USER	16
+#define PHYCLK_USBHOST20_PHYCLOCK_HSIC1_USER	17
+#define SCLK_USBHOST20_48M		18
+#define SCLK_USBHOST20_HSIC_480M	19
+#define OSCCLK_PHY_CLKOUT_USB20_HSIC_PHY	20
+#define FSYS0_NR_CLK			21
 
 /* FSYS1 */
 #define ACLK_MMC1			1

-- 
2.56.1

