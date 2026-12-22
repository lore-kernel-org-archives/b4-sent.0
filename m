From: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
Date: Tue, 22 Dec 2026 04:50:03 -0700
Subject: [PATCH v2 1/2] ARM: dts: ti: omap: overo: use mmc-pwrseq-simple
 for the WiFi nReset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-overo-fixes-v2-1-8543c7e5609c@gmail.com>
References: <20261222-overo-fixes-v2-0-8543c7e5609c@gmail.com>
In-Reply-To: <20261222-overo-fixes-v2-0-8543c7e5609c@gmail.com>
To: Aaro Koskinen <aaro.koskinen@iki.fi>, 
 Andreas Kemnade <andreas@kemnade.info>, Kevin Hilman <khilman@baylibre.com>, 
 Roger Quadros <rogerq@kernel.org>, Tony Lindgren <tony@atomide.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-omap@vger.kernel.org, devicetree@vger.kernel.org, 
 stable@vger.kernel.org, Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797940205; l=2609;
 i=andrey.vyetchnost@gmail.com; s=20261221; h=from:subject:message-id;
 bh=VRH88fG3PlIsdtRklPbfZJiOYE+GnDaQlbU9o3DlmlI=;
 b=Yh+82SWlfRTVGFPkrJmTrHDkDfaUvKpryi+6MPNvd7ahsXSDUKRtvLlqvSubVtCTRvHSkQlF/
 rAFsooeJYyADKPwfmWn2e8YHLyuIVPkXMkGMrnhrVhAX9luT+QzFGcU
X-Developer-Key: i=andrey.vyetchnost@gmail.com; a=ed25519;
 pk=BY/vTaNMJOYvKhLwato2Ci6YRKgX5gQp+diwUL2/zlM=
X-Endpoint-Received: by B4 Relay for andrey.vyetchnost@gmail.com/20261221 with auth_id=1954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The W3CBW003C WiFi module's nReset line (gpio_16) is described as a
fixed regulator, used as the vqmmc-supply of mmc2, without
enable-active-high. A fixed regulator without that property is active
low, so when the MMC core enables vqmmc to power up the card, it drives
nReset low and holds the module in reset during initialisation:

  mmc1: Failed to initialize a non-removable card

nReset is a reset line, not a supply. Describe it as one: replace the
regulator with an mmc-pwrseq-simple node whose reset-gpios is the line,
active low, keeping its pinctrl and the 10 ms delay after power-on, and
use it as the mmc-pwrseq of mmc2. The power-on line stays the vmmc-supply
regulator. With this, the SDIO card is detected, libertas_sdio loads its
firmware and wlan0 comes up.

Tested on a Gumstix Overo FE (OMAP3530 ES3.1) on a Tobi with
Linux 6.18.67.

Fixes: 94647a30124e ("ARM: dts: omap3-overo: Enable WiFi/BT combo")
Cc: stable@vger.kernel.org
Suggested-by: Andreas Kemnade <andreas@kemnade.info>
Signed-off-by: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
---
 arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi | 15 ++++++---------
 1 file changed, 6 insertions(+), 9 deletions(-)

diff --git a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
index 2793821b2..54b16e9be 100644
--- a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
+++ b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
@@ -61,16 +61,13 @@ w3cbw003c_npoweron: regulator-w3cbw003c-npoweron {
 		enable-active-high;
 	};
 
-	/* Regulator to trigger the nReset signal of the Wifi module */
-	w3cbw003c_wifi_nreset: regulator-w3cbw003c-wifi-nreset {
+	/* Holds the WiFi module in reset until it is powered */
+	w3cbw003c_wifi_pwrseq: wifi-pwrseq {
+		compatible = "mmc-pwrseq-simple";
 		pinctrl-names = "default";
 		pinctrl-0 = <&w3cbw003c_pins &w3cbw003c_2_pins>;
-		compatible = "regulator-fixed";
-		regulator-name = "regulator-w3cbw003c-wifi-nreset";
-		regulator-min-microvolt = <3300000>;
-		regulator-max-microvolt = <3300000>;
-		gpio = <&gpio1 16 GPIO_ACTIVE_HIGH>;		/* gpio_16: WiFi nReset */
-		startup-delay-us = <10000>;
+		reset-gpios = <&gpio1 16 GPIO_ACTIVE_LOW>;	/* gpio_16: WiFi nReset */
+		post-power-on-delay-ms = <10>;
 	};
 };
 
@@ -179,7 +176,7 @@ &mmc2 {
 	pinctrl-names = "default";
 	pinctrl-0 = <&mmc2_pins>;
 	vmmc-supply = <&w3cbw003c_npoweron>;
-	vqmmc-supply = <&w3cbw003c_wifi_nreset>;
+	mmc-pwrseq = <&w3cbw003c_wifi_pwrseq>;
 	bus-width = <4>;
 	cap-sdio-irq;
 	non-removable;

-- 
Git-157)

