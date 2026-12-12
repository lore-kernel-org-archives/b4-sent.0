From: Shashwath <shashwath.manjunath@gmail.com>
Date: Sat, 12 Dec 2026 09:20:33 -0800
Subject: [PATCH 6/6] ARM: dts: apple: Fix PMD alignment, chosen
 framebuffer, and aic1 example
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-n94ap-dts-v1-6-0d0516171be4@gmail.com>
References: <20261212-b4-n94ap-dts-v1-0-0d0516171be4@gmail.com>
In-Reply-To: <20261212-b4-n94ap-dts-v1-0-0d0516171be4@gmail.com>
To: robh@kernel.org, conor+dt@kernel.org, krzk+dt@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797096037; l=3368;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=LXgyKOyjQLHF/VHn4b6TArEiG9o2SfdDMRIuSTyO46M=;
 b=xLegTWmC+7xtdCRcxrEOR9yljcVWJgbzuRBv+ZYt5v8/ezbcvxGcYKuEJHQ8e7XeWk+Yf7Hrd
 Awq1lby01CZAEkBQSsekk7burbtfpA3xCNIFWV36o6m2ttnRLA0Ebwo
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
 .../bindings/interrupt-controller/apple,aic1.yaml  |  2 +-
 arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts      | 37 ++++++++++------------
 2 files changed, 17 insertions(+), 22 deletions(-)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
index 17aa2c616..e31081de6 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/apple,aic1.yaml
@@ -48,7 +48,7 @@ examples:
         #size-cells = <1>;
 
         aic: interrupt-controller@f200000 {
-            compatible = "aic,1";
+            compatible = "apple,aic1";
             reg = <0xf200000 0x10000>;
             interrupt-controller;
             #interrupt-cells = <1>;
diff --git a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
index d8e577ece..be1a61149 100644
--- a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
+++ b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
@@ -79,17 +79,25 @@ chosen {
 		 * device.  earlycon on the 30-pin connector's UART0: that is
 		 * the only console until the panel and the USB gadget are up.
 		 */
-		bootargs = "earlycon=s3c6400,0x32500000 keep_bootcon lpj=5000000 root=/dev/ram0 rw rootwait panic=10 loglevel=8 ignore_loglevel g_cdc.host_addr=02:94:00:00:00:01 g_cdc.dev_addr=02:94:00:00:00:02 iomem=relaxed";
-		/* the loader patches both (scripts/assemble.py) */
-		linux,initrd-start = <0x88000000>;
-		linux,initrd-end   = <0x88000000>;
+		bootargs = "console=ttySAC0,115200n8";
+
+		framebuffer@9f8f4000 {
+			compatible = "simple-framebuffer";
+			reg = <0x9f8f4000 0x258000>;
+			width = <640>;
+			height = <960>;
+			stride = <2560>;
+			format = "a8r8g8b8";
+			memory-region = <&fb_region>;
+			status = "okay";
+		};
 	};
 
 	/* 512 MiB from 0x80000000; the framebuffer iBoot leaves sits above
 	 * this, at the top of DRAM. */
 	memory@80000000 {
 		device_type = "memory";
-		reg = <0x80000000 0x1f6fc000>;
+		reg = <0x80000000 0x1f8f4000>;
 	};
 
 	reserved-memory {
@@ -105,26 +113,13 @@ fb_region: framebuffer@9f8f4000 {
 		};
 
 		/* a core leaves reset at physical 0, an alias of this page;
-		 * platsmp.c keeps its trampoline here */
+		 * platsmp.c keeps its trampoline here (2 MiB PMD-aligned) */
 		cpu_reset_page: cpu-reset@80000000 {
-			reg = <0x80000000 0x1000>;
+			reg = <0x80000000 0x200000>;
 			no-map;
 		};
 	};
 
-	/* iBoot's scanout, as it leaves it: the 4S's panel is portrait
-	 * 640x960, one line 640 x 4 bytes, at the controller's own base. */
-	framebuffer0: framebuffer@9f8f4000 {
-		compatible = "simple-framebuffer";
-		reg = <0x9f8f4000 0x258000>;
-		width = <640>;
-		height = <960>;
-		stride = <2560>;
-		format = "a8r8g8b8";
-		memory-region = <&fb_region>;
-		status = "okay";
-	};
-
 	cpus {
 		#address-cells = <1>;
 		#size-cells = <0>;
@@ -156,7 +151,7 @@ cpu1: cpu@901 {
 	 */
 	l2: cache-controller@3e000000 {
 		compatible = "arm,pl310-cache";
-		reg = <0x3e000000 0x1000>, <0x3fd00000 0x2000>;
+		reg = <0x3e000000 0x1000>;
 		cache-unified;
 		cache-level = <2>;
 		arm,tag-latency = <2 2 1>;

-- 
Git-157)

