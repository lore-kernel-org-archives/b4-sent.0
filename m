From: Igor Velkov <iav@iav.lv>
Date: Tue, 15 Dec 2026 19:22:02 +0000
Subject: [PATCH v2 4/4] arm64: dts: rockchip: Make the fault LED the panic
 indicator on Kobol Helios64
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-h64-usb-fault-leds-v2-4-2ec9f8eb7b14@iav.lv>
References: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
In-Reply-To: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=741; i=iav@iav.lv;
 h=from:subject:message-id; bh=xW4CzyAIw1dw8/zmd9ZyTs4y3EdSbhjcZM0/x2UJfZE=;
 b=kA0DAAoWMpeVi+pfeQMByyZiAGshk1yizo8S0N/TdVqwwn4ETwyF3qc7ARwnXbPTPQnls9EC3
 oh1BAAWCgAdFiEEkMIo2mik1f1PSDfgMpeVi+pfeQMFAmshk1wACgkQMpeVi+pfeQOGuwEA7Etx
 zYKaqHbX2BgYa77GQ0iAquEm8a8FwCp/fE8pCx4BAM9qQnjaVaoNmzRij/0z7n7iezWPcpU5uNJ
 Ss6NMNbEH
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The red fault LED has no trigger. Mark it as the panic indicator, so it
blinks when the kernel panics.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts b/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
index f89be11ff0f1..07d27fcd6ec2 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
@@ -143,6 +143,7 @@ led-1 {
 			label = "helios64:red:fault";
 			gpios = <&gpio0 RK_PB5 GPIO_ACTIVE_HIGH>;
 			default-state = "keep";
+			panic-indicator;
 		};
 
 		led-2 {

-- 
2.53.0

