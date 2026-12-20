From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sun, 20 Dec 2026 11:55:16 +0700
Subject: [PATCH 4/4] ARM: tegra: roth: Hook up both panel supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-lg-lh500wx1-panel-v1-4-e4a5719727f0@gmail.com>
References: <20261220-lg-lh500wx1-panel-v1-0-e4a5719727f0@gmail.com>
In-Reply-To: <20261220-lg-lh500wx1-panel-v1-0-e4a5719727f0@gmail.com>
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
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797742513; l=1194;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=Z+NEZRZFvyRfOUxsQHnHifsBymlYxROl6u7dtLVGy5U=;
 b=5MYMJRlHM+5qhREL4r6RhGazMtFLXSVFeiXnYgrSy6oRDLL3xVOb5RFTzm1gvBquqO5wUni7e
 FJdCT+fmaX4AAnJA73uw5/STy3asTDs63q0BBpnyzb2OL8cvyCbs1HS
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hand the 2.8 V rail to the panel instead of keeping it always on, so
it is switched off with the display.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm/boot/dts/nvidia/tegra114-roth.dts | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/arch/arm/boot/dts/nvidia/tegra114-roth.dts b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
index c73894b3e830..dcae5bc66911 100644
--- a/arch/arm/boot/dts/nvidia/tegra114-roth.dts
+++ b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
@@ -43,7 +43,9 @@ panel@0 {
 				compatible = "lg,lh500wx1-sd03";
 				reg = <0>;
 
-				power-supply = <&vdd_lcd>;
+				vcc-supply = <&vdd_lcd>;
+				vdd-supply = <&vdd_2v8_display>;
+
 				backlight = <&backlight>;
 				reset-gpios = <&gpio TEGRA_GPIO(H, 3) GPIO_ACTIVE_LOW>;
 			};
@@ -877,12 +879,10 @@ smps10_out2 {
 						regulator-boot-on;
 					};
 
-					ldo2 {
+					vdd_2v8_display: ldo2 {
 						regulator-name = "vdd-2v8-display";
 						regulator-min-microvolt = <2800000>;
 						regulator-max-microvolt = <2800000>;
-						regulator-always-on;
-						regulator-boot-on;
 					};
 
 					vdd_1v2_ap: ldo3 {

-- 
2.56.1

