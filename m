From: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
Date: Mon, 21 Dec 2026 15:41:34 -0700
Subject: [PATCH 2/2] ARM: dts: ti: omap: overo: add the CPU supply for
 voltage scaling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-overo-fixes-v1-2-7de627965441@gmail.com>
References: <20261221-overo-fixes-v1-0-7de627965441@gmail.com>
In-Reply-To: <20261221-overo-fixes-v1-0-7de627965441@gmail.com>
To: Aaro Koskinen <aaro.koskinen@iki.fi>, 
 Andreas Kemnade <andreas@kemnade.info>, Kevin Hilman <khilman@baylibre.com>, 
 Roger Quadros <rogerq@kernel.org>, Tony Lindgren <tony@atomide.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-omap@vger.kernel.org, devicetree@vger.kernel.org, 
 Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892896; l=1407;
 i=andrey.vyetchnost@gmail.com; s=20261221; h=from:subject:message-id;
 bh=LWtC/cARdHBM9QjWf9Py4sf5UuKfNnEDWQHG1HhPwYI=;
 b=MPCmyCuGonIJz+F6hMDmJPKylGxvQW/rmYMjaeLLgsVPXjp7+amGdhx9ya4VTncq/WH8YxHf0
 7bN3ln8L1WnDXtkfBHiHoPiMJRzetNSuPjclHbDiHH8leY0hBwt4E3i
X-Developer-Key: i=andrey.vyetchnost@gmail.com; a=ed25519;
 pk=BY/vTaNMJOYvKhLwato2Ci6YRKgX5gQp+diwUL2/zlM=
X-Endpoint-Received: by B4 Relay for andrey.vyetchnost@gmail.com/20261221 with auth_id=1954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Overo device tree gives cpu@0 no cpu0-supply, so cpufreq switches
the MPU between the operating points of omap34xx.dtsi (125 to 600 MHz)
without changing VDD1, which stays at the 1.2 V the TWL4030 starts
with. That is the 500 MHz operating point: 550 and 600 MHz need 1.27 V
and 1.35 V, so under load the CPU runs below its rated voltage.

Link the CPU to the TWL4030 VDD1 regulator, as other OMAP3 boards with
a TWL4030 do (omap3-beagle, for example), so the voltages of the
operating points are applied.

Tested on a Gumstix Overo FE (OMAP3530 ES3.1) on a Tobi with
Linux 6.18.67. VDD1_VSEL (TWL4030 0x4b, register 0xb9) read 0x30
(1.2 V) at 600 MHz before this change; after it, it reads 0x3c
(1.35 V) at 600 MHz and 0x36 (1.275 V) at 550 MHz, and the regulator
summary lists cpu0 as a consumer of VDD1.

Signed-off-by: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
---
 arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
index dde53b9eb..b2a85e5fd 100644
--- a/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
+++ b/arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi
@@ -8,6 +8,11 @@
  */
 
 / {
+	cpus {
+		cpu@0 {
+			cpu0-supply = <&vcc>;
+		};
+	};
 
 	memory@0 {
 		device_type = "memory";

-- 
Git-157)

