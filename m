From: Igor Velkov <iav@iav.lv>
Date: Thu, 03 Dec 2026 20:51:02 +0000
Subject: [PATCH 4/4] arm64: dts: rockchip: Make the fault LED the panic
 indicator on Kobol Helios64
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-h64-usb-fault-leds-v1-4-8d2ff6b6c742@iav.lv>
References: <20261203-h64-usb-fault-leds-v1-0-8d2ff6b6c742@iav.lv>
In-Reply-To: <20261203-h64-usb-fault-leds-v1-0-8d2ff6b6c742@iav.lv>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=741; i=iav@iav.lv;
 h=from:subject:message-id; bh=5PHVKNqjb6T5u+zAwD4xk77nE9psKYtCYGpd98d3SJk=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmC10z5fsp2f/qqYhF+K0LqlsDZ2SvO6+nP0y3nerRP6
 86dhm+TO0pZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEFv1jZLi1pzmed86LFYd9
 on7H6HQU/FV29ulj2BB4+ey0+zO93lxl+F8sI1j4yU1K7bT4Vlf5Bp650/Svbl85cQ7/9+VnJnd
 0NfMCAA==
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
index 64b7a3ed7c75..15bd5bb384f8 100644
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
2.43.0

