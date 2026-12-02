From: Igor Velkov <iav@iav.lv>
Date: Wed, 02 Dec 2026 07:30:37 +0000
Subject: [PATCH] arm64: dts: rockchip: Lower the SPI flash frequency on
 ROCK Pi 4A/B/C
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-rp4-spi-10mhz-v1-1-1aaeeee61442@iav.lv>
X-B4-Tracking: v=1; b=H4sIABzJD2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKFbVGCiW1yQqWtokJtRpWtuYG6WbJFobGRmmaIE1FNQlJqWWQE2Lzq
 2thYA1NP5PF8AAAA=
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Stefan Nagy <stefan.nagy@ixypsilon.net>, Dragan Simic <dsimic@manjaro.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2878; i=iav@iav.lv;
 h=from:subject:message-id; bh=mQfz5XksPxkM/3p5lYr4bYSQ+5uPH96rDXeoV4fJAIU=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNn8J+XOGp3YuHFj8EOreqYLh+42+qo73XA1DFNVuR55i
 +2K/eq6jlIWBjEuBlkxRZYJhzRuZSy5+tffw/wBzBxWJpAhDFycAjCRH80M/1Sb3//fE7/s0LYY
 tmMhanFnso4cXGU7vVo1Ore7Jfqk6XxGhrZgTd1bZ28ULfNIP3238fzxnpYUDtXzrLt/fDzXKLZ
 9FgcA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a ROCK Pi 4A (XTX XT25F32B flash) running v7.4-rc3, reads from the
SPI NOR flash come back corrupted from 16.5 MHz up. With clk_spi1 at
198 MHz, three reads at each of 9.9, 12.4 and 14.1 MHz match a 4 MiB
test image written at 9.9 MHz byte for byte; at 16.5 MHz every read
differs from it in 90k to 450k bytes, and at 24.75 and 33 MHz the JEDEC
ID reads as ff, so the flash is not probed. spi-rockchip caps the bus
clock at 50 MHz and divides clk_spi1 by an even number, so the 108 MHz
now in the device tree becomes 49.5 MHz. Raising the drive strength of
the SPI pins to 12 mA, or setting rx-sample-delay-ns on the controller
(5 to 45 ns), does not make 16.5 MHz reliable.

A Helios64, with the same SoC and SPI1 pins, reads its W25Q128 cleanly
at 24.75 MHz, so the limit is not in the SoC or the driver.

Go back to 10 MHz, the value used before the commit in Fixes. Tested on
ROCK Pi 4A; 4B and 4C return to the same earlier value.

Fixes: fa16d7a820e4 ("arm64: dts: rockchip: Increase maximum frequency of SPI flash for ROCK Pi 4A/B/C")
Cc: stable@vger.kernel.org
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4a.dts | 2 +-
 arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4b.dts | 2 +-
 arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4c.dts | 2 +-
 3 files changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4a.dts b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4a.dts
index 32d6bce5e3d4..f2530339593c 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4a.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4a.dts
@@ -19,6 +19,6 @@ &spi1 {
 	flash@0 {
 		compatible = "jedec,spi-nor";
 		reg = <0>;
-		spi-max-frequency = <108000000>;
+		spi-max-frequency = <10000000>;
 	};
 };
diff --git a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4b.dts b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4b.dts
index 55285c7c6e54..672ff0b1eb6c 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4b.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4b.dts
@@ -37,7 +37,7 @@ &spi1 {
 	flash@0 {
 		compatible = "jedec,spi-nor";
 		reg = <0>;
-		spi-max-frequency = <108000000>;
+		spi-max-frequency = <10000000>;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4c.dts b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4c.dts
index 5dc5505b58e2..12d4a4d95783 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4c.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-rock-pi-4c.dts
@@ -49,7 +49,7 @@ &spi1 {
 	flash@0 {
 		compatible = "jedec,spi-nor";
 		reg = <0>;
-		spi-max-frequency = <108000000>;
+		spi-max-frequency = <10000000>;
 	};
 };
 

---
base-commit: 3e016cc87fb9ff7b4174f9338cbd31314428c1a7
change-id: 20261202-rp4-spi-10mhz-7076c8a3269d

Best regards,
-- 
Igor Velkov <iav@iav.lv>

