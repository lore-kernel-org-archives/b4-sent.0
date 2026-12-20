From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sun, 20 Dec 2026 11:55:15 +0700
Subject: [PATCH 3/4] ARM: tegra: roth: Add the panel reset GPIO
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-lg-lh500wx1-panel-v1-3-e4a5719727f0@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797742513; l=770;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=arcgl584GL5zFlfOvsvFsSzbXrwJDKZxLTpymoKH5fU=;
 b=7Ih81TBTUIynmGu0wZwZ77Z85HTscxEm39uTBiqHCQPcZpLwxX3XsDApzVP77ObYz9YjxjFHv
 QYO4oa/p/nQDPMnn2vhqQl2b1BIGXc3iPFNMGCpFnNgB0S7GZBRHRFW
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The LH500WX1-SD03 reset line is wired to PH3, as in the NVIDIA
downstream board file. Describe it so the panel driver can reset the
panel before running its init sequence.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm/boot/dts/nvidia/tegra114-roth.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/nvidia/tegra114-roth.dts b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
index f48d5c37e848..c73894b3e830 100644
--- a/arch/arm/boot/dts/nvidia/tegra114-roth.dts
+++ b/arch/arm/boot/dts/nvidia/tegra114-roth.dts
@@ -45,6 +45,7 @@ panel@0 {
 
 				power-supply = <&vdd_lcd>;
 				backlight = <&backlight>;
+				reset-gpios = <&gpio TEGRA_GPIO(H, 3) GPIO_ACTIVE_LOW>;
 			};
 		};
 	};

-- 
2.56.1

