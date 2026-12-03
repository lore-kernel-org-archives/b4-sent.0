From: Ivan Pfarher <ipfarher@gmail.com>
Date: Thu, 03 Dec 2026 10:04:15 +0100
Subject: [PATCH v2 1/4] ARM: dts: allwinner: orangepi-zero-plus2: Add LPO
 clock for AP6212
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-orangepi-zero-plus2-fixes-v2-1-286df6b782f4@gmail.com>
References: <20261203-orangepi-zero-plus2-fixes-v2-0-286df6b782f4@gmail.com>
In-Reply-To: <20261203-orangepi-zero-plus2-fixes-v2-0-286df6b782f4@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Ivan Pfarher <ipfarher@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796288655; l=1903;
 i=ipfarher@gmail.com; s=20261120; h=from:subject:message-id;
 bh=i1I+BTDlU/TRArK2ZIJEXHYlvw6ACAcFMMhUOCCU2Ow=;
 b=l2AYNm1r1DzMMV51GlntQWPaFN5eSB6eogv0ukXwp0ne0HaOInZGDkqAfbzlzGtrhEbSIIQkB
 8GE2PGRxETmAf5bDG0W/L/apGH3Zl7yj913+pPavvShgXPH4Z336Hb9
X-Developer-Key: i=ipfarher@gmail.com; a=ed25519;
 pk=3DMYyz/xl+KRAx2TNGJpheG+5QUm7lqHhKXFqVu2TmY=
X-Endpoint-Received: by B4 Relay for ipfarher@gmail.com/20261120 with auth_id=1582
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The H3 version of the Orange Pi Zero Plus2 is the same board as the H5
version, with the same AP6212 WiFi/BT module. Its LPO input is wired to
the RTC clock output (net AP-CK32KO from X32KFOUT in the schematic), but
nothing in the device tree references that clock, so it is disabled as
unused during late boot. Without the LPO, the Bluetooth ROM answers
HCI_Reset and nothing else, so the controller can never be brought up.

Reference the clock from the WiFi power sequence, as done for the H5
version.

Not tested on the H3 variant. The same change was tested on the H5
variant of the board (Linux 6.6.160), where it makes the Bluetooth
controller answer HCI commands. Build-tested only against current
mainline.

This problem was investigated, and the patch drafted, in an interactive
session with an AI coding assistant (Claude by Anthropic). The submitter
reviewed the change and ran the tests described above.

Fixes: cd3f03df13d4 ("ARM: dts: sun8i: Add initial Orangepi Zero Plus 2 H3 support")
Signed-off-by: Ivan Pfarher <ipfarher@gmail.com>
---
 arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts b/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
index 97a3565ac..852723e94 100644
--- a/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
+++ b/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
@@ -45,6 +45,7 @@
 
 #include "sun8i-h3.dtsi"
 
+#include <dt-bindings/clock/sun6i-rtc.h>
 #include <dt-bindings/gpio/gpio.h>
 
 / {
@@ -94,6 +95,8 @@
 
 	wifi_pwrseq: pwrseq {
 		compatible = "mmc-pwrseq-simple";
+		clocks = <&rtc CLK_OSC32K_FANOUT>;
+		clock-names = "ext_clock";
 		reset-gpios = <&pio 0 9 GPIO_ACTIVE_LOW>; /* PA9 */
 		post-power-on-delay-ms = <200>;
 	};

-- 
2.43.0

