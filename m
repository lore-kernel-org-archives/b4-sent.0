From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Tue, 22 Dec 2026 00:54:07 +0700
Subject: [PATCH v2 4/4] ARM: tegra: roth: Add simple-framebuffer node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-lg-lh500wx1-panel-v2-4-6d3c57df97a5@gmail.com>
References: <20261222-lg-lh500wx1-panel-v2-0-6d3c57df97a5@gmail.com>
In-Reply-To: <20261222-lg-lh500wx1-panel-v2-0-6d3c57df97a5@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Thierry Reding <thierry.reding@gmail.com>, Sam Ravnborg <sam@ravnborg.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797875643; l=2052;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=H0RBDdH1u/15wjFLP2OWvp5+NrIghK0/vUEjG4lNfzM=;
 b=AnaTZscBLAtqyY4fnDUK70/3N88r8V54dRL9k84f1CDMB1T7fZarXO8+hRVCzfzD91He38+h3
 8s/gBKE138ZAL8b2f49okG3OjOe2TqF/j0bN7NzlqDbmeybjNvexaJ9
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the bootloader-initialized 720x1280 a8r8g8b8 framebuffer at
0xace23000 with a matching no-map reserved-memory region, along with
its display clocks, power domain, and panel supplies so simpledrm can
keep the display active until tegra-drm takes over.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm/boot/dts/nvidia/tegra114-roth.dts | 33 ++++++++++++++++++++++++++++++
 1 file changed, 33 insertions(+)

diff --git a/arch/arm/boot/dts/nvidia/tegra114-roth.dts b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
index dcae5bc66911..12ae1a658d42 100644
--- a/arch/arm/boot/dts/nvidia/tegra114-roth.dts
+++ b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
@@ -9,11 +9,33 @@ / {
 	compatible = "nvidia,roth", "nvidia,tegra114";
 
 	chosen {
+		#address-cells = <1>;
+		#size-cells = <1>;
+		ranges;
+
 		/* SHIELD's bootloader's arguments need to be overridden */
 		bootargs = "console=ttyS0,115200n8 console=tty1 gpt fbcon=rotate:1";
 		/* SHIELD's bootloader will place initrd at this address */
 		linux,initrd-start = <0x82000000>;
 		linux,initrd-end = <0x82800000>;
+
+		framebuffer@ace23000 {
+			compatible = "simple-framebuffer";
+			reg = <0xace23000 0x713400>;
+			memory-region = <&framebuffer_reserved>;
+			width = <720>;
+			height = <1280>;
+			stride = <(720 * 4)>;
+			format = "a8r8g8b8";
+			clocks = <&tegra_car TEGRA114_CLK_DISP1>,
+				 <&tegra_car TEGRA114_CLK_DSIA>,
+				 <&tegra_car TEGRA114_CLK_DSIALP>,
+				 <&tegra_car TEGRA114_CLK_PLL_D_OUT0>;
+			power-domains = <&pd_core>;
+			vcc-supply = <&vdd_lcd>;
+			vdd-supply = <&vdd_2v8_display>;
+			display = <&dsia>;
+		};
 	};
 
 	aliases {
@@ -33,6 +55,17 @@ memory@80000000 {
 		reg = <0x80000000 0x79600000>;
 	};
 
+	reserved-memory {
+		#address-cells = <1>;
+		#size-cells = <1>;
+		ranges;
+
+		framebuffer_reserved: framebuffer@ace23000 {
+			reg = <0xace23000 0x713400>;
+			no-map;
+		};
+	};
+
 	host1x@50000000 {
 		dsi@54300000 {
 			status = "okay";

-- 
2.56.1

