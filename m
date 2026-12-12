From: Shashwath <shashwath.manjunath@gmail.com>
Date: Sat, 12 Dec 2026 10:39:08 -0800
Subject: [PATCH 4/4] ARM: dts: apple: Fix cpu-reset, uart0, gyro@68, and
 Makefile SPDX
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-n94ap-dts-v1-4-4b9006995990@gmail.com>
References: <20261212-b4-n94ap-dts-v1-0-4b9006995990@gmail.com>
In-Reply-To: <20261212-b4-n94ap-dts-v1-0-4b9006995990@gmail.com>
To: conor+dt@kernel.org, robh@kernel.org, krzk+dt@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797100749; l=2678;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=Ki9VIqx9HRcSX+MTwLXLUalGitQCIM+ttu4FWLGkBec=;
 b=0AimBC4+n7YKQ7dzrCxOG/gQv01sO72KZDA5wNtoPwSYQ8D++XU8u6fughA95mxOsg6JGW6bM
 U7DNgt8P4plBqpNkLAOmxC9dV67rllSLhc0eBz73RhgzkZldG43Z82P
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
 .../devicetree/bindings/serial/apple,s5l-uart.yaml  | 21 ---------------------
 arch/arm/boot/dts/apple/Makefile                    |  1 +
 arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts       | 10 +++++-----
 3 files changed, 6 insertions(+), 26 deletions(-)

diff --git a/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml b/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml
deleted file mode 100644
index 12b8e9f46..000000000
--- a/Documentation/devicetree/bindings/serial/apple,s5l-uart.yaml
+++ /dev/null
@@ -1,21 +0,0 @@
-# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
-%YAML 1.2
----
-$id: http://devicetree.org/schemas/serial/apple,s5l-uart.yaml#
-$schema: http://devicetree.org/meta-schemas/core.yaml#
-
-title: Apple S5L UART Controller
-
-maintainers:
-  - Shashwath <shashwath.manjunath@gmail.com>
-
-properties:
-  compatible:
-    enum:
-      - apple,s5l8940x-uart
-      - apple,s5l-uart
-
-required:
-  - compatible
-
-additionalProperties: true
diff --git a/arch/arm/boot/dts/apple/Makefile b/arch/arm/boot/dts/apple/Makefile
index 39958e03c..33bc97a62 100644
--- a/arch/arm/boot/dts/apple/Makefile
+++ b/arch/arm/boot/dts/apple/Makefile
@@ -1 +1,2 @@
+# SPDX-License-Identifier: GPL-2.0
 dtb-$(CONFIG_ARCH_APPLE_S5L) += s5l8940x-iphone4s.dtb
diff --git a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
index 893e8b112..18fa53d5c 100644
--- a/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
+++ b/arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts
@@ -111,8 +111,7 @@ fb_region: framebuffer@9f8f4000 {
 		/* a core leaves reset at physical 0, an alias of this page;
 		 * platsmp.c keeps its trampoline here (2 MiB PMD-aligned) */
 		cpu_reset_page: cpu-reset@80000000 {
-			reg = <0x80000000 0x200000>;
-			no-map;
+			reg = <0x80000000 0x1000>;
 		};
 	};
 
@@ -309,7 +308,8 @@ battery: hdq@2a00000 {
 		/* UART0: the 30-pin connector's serial console (ADT uart0,
 		 * "boot-console"). */
 		uart0: serial@2500000 {
-			compatible = "apple,s5l-uart", "samsung,s3c6400-uart";
+			compatible = "apple,s5l8940x-uart", "apple,s5l-uart",
+				     "samsung,s3c6400-uart";
 			reg = <0x2500000 0x1000>;
 			interrupts = <21>;
 			clocks = <&uart_clk>, <&uart_clk>;
@@ -780,9 +780,9 @@ accelerometer@19 {
 					       "0", "0", "1";
 			};
 
-			gyro@6a {
+			gyro@68 {
 				compatible = "st,l3g4200d-gyro";
-				reg = <0x6a>;
+				reg = <0x68>;
 				mount-matrix = "1", "0", "0",
 					       "0", "1", "0",
 					       "0", "0", "1";

-- 
Git-157)

