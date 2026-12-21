From: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
Date: Mon, 21 Dec 2026 15:41:33 -0700
Subject: [PATCH 1/2] ARM: dts: ti: omap: overo: fix polarity of the WiFi
 nReset regulator
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-overo-fixes-v1-1-7de627965441@gmail.com>
References: <20261221-overo-fixes-v1-0-7de627965441@gmail.com>
In-Reply-To: <20261221-overo-fixes-v1-0-7de627965441@gmail.com>
To: Aaro Koskinen <aaro.koskinen@iki.fi>, 
 Andreas Kemnade <andreas@kemnade.info>, Kevin Hilman <khilman@baylibre.com>, 
 Roger Quadros <rogerq@kernel.org>, Tony Lindgren <tony@atomide.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-omap@vger.kernel.org, devicetree@vger.kernel.org, 
 stable@vger.kernel.org, Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892895; l=1593;
 i=andrey.vyetchnost@gmail.com; s=20261221; h=from:subject:message-id;
 bh=hfnC51Sc/1ZZvVofwbWo6hmh8mF4Rpu+r0bbr6oKOnE=;
 b=fvWWcpmtcvYCdtCVQ4SDC9bMMAkPL4MfiW1LCAO5EZcRjOVKkVOH7QtGnxO2A4/gxm/ObCICi
 UHXR2ZumI1/DNDt8gbBj9Pq2SBv+kylvFRvP7EKm2rA55gQpsHLRLOM
X-Developer-Key: i=andrey.vyetchnost@gmail.com; a=ed25519;
 pk=BY/vTaNMJOYvKhLwato2Ci6YRKgX5gQp+diwUL2/zlM=
X-Endpoint-Received: by B4 Relay for andrey.vyetchnost@gmail.com/20261221 with auth_id=1954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The W3CBW003C WiFi module's nReset line (gpio_16) is described as a
fixed regulator, used as the vqmmc-supply of mmc2, but without the
enable-active-high property. A fixed regulator without it is active
low, so when the MMC core enables vqmmc to power up the card, it drives
nReset low and holds the module in reset during initialisation:

  mmc1: Failed to initialize a non-removable card

Enabling the regulator has to release the module from reset, so the
line must be driven high. Add enable-active-high, which also matches
the GPIO_ACTIVE_HIGH flag already in the gpio property. With it, the
SDIO card is detected, libertas_sdio loads its firmware and wlan0
comes up.

Tested on a Gumstix Overo FE (OMAP3530 ES3.1) on a Tobi with
Linux 6.18.67.

Fixes: 94647a30124e ("ARM: dts: omap3-overo: Enable WiFi/BT combo")
Cc: stable@vger.kernel.org
Signed-off-by: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
---
 arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
index 2793821b2..dde53b9eb 100644
--- a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
+++ b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
@@ -70,6 +70,7 @@ w3cbw003c_wifi_nreset: regulator-w3cbw003c-wifi-nreset {
 		regulator-min-microvolt = <3300000>;
 		regulator-max-microvolt = <3300000>;
 		gpio = <&gpio1 16 GPIO_ACTIVE_HIGH>;		/* gpio_16: WiFi nReset */
+		enable-active-high;
 		startup-delay-us = <10000>;
 	};
 };

-- 
Git-157)

