From: YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
Date: Mon, 28 Dec 2026 02:07:32 +0800
Subject: [PATCH] arm64: dts: amlogic: fix Wi-Fi host-wake interrupt on
 Xiaomi Mi Box 4
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mibox4-fix-wifi-irq-v1-1-e88f31d6596e@stu.hqu.edu.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMWQqDMBSF4a3IffZCkjrhVqQPDjf1CE5Jq4K49
 6b28eNw/pO8OIinMjrJyQaPeQrQcURtX08vYXTBZJTJtDEFj2jmI2GLg3dYMNzKqerywtZKq+R
 B4bk4CftdrZ5/+08zSPv+pei6vqY5X5V3AAAA
X-Change-ID: 20261228-mibox4-fix-wifi-irq-50d78fa01043
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org, YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1648;
 i=raspberrykan@stu.hqu.edu.cn; h=from:subject:message-id;
 bh=5dWnjaRz6blGYJGreZZd9HYQ0RxR+HRQSYG+3CxevAk=;
 b=owEBbQKS/ZANAwAKAZoNcluxItUHAcsmYgBrMVPoxkJH98oq6De1EsTBoBoRBt/q9Tw9sLooy
 h1nfSJruvyJAjMEAAEKAB0WIQTDd02egjFwFlgfDD2aDXJbsSLVBwUCazFT6AAKCRCaDXJbsSLV
 B6QED/9L9TYdFvcS2JvIPxRTMNuv7bwUchPxmUoaR0gUoKqmHIVT7apLMprwgzvSx2tRB0d8SmO
 aiG0B2xQv7+LLyw2wcPEAbf3jR3ZCYz3qkvKMDM6mQmYTX/jR2+mfZI1few8JSvoKwaKPhH1g/h
 77gj39Yym03a5MlqgIpyxl2vBUyF/J2nDNk0Ueltu+ZQlOp0ZuJT6bv4bsARO58vkftKO9DEYPw
 uzLHOKEt1KZ5S4qceOVLODOq8Fd0xRYNAVoFr9f+GP+yqmxX6dxAlILA/bKz3uIRgu0FnPiPshO
 9/7A31APKnsZLd/8Zx+a+h9WkohNGA/bYW4WPbBSQ6zyKYzQ3rMAP3w0N6igQjDIyXupYA3JgIV
 K5FrR7YRZi6Q6Zh9gis/sbGPCLICgPl4iRArdOAfAlTL7hFzbrJc4Gf2NXIOqEMwt825EECWsRn
 tqwuBicBFZyQ1exgkM8pxK85ifV4XQ8HbVCryspvP6hVMSlSctmks3Le6STEfhTYPp/ToUK/QtR
 rgVPTWKwJ6sDIrux2aQehcxvoyOi27yiOC7FlX/l3UY03vScbrDYtt2vzEzniwlNUw90X/Ff+rc
 RZKWF4wwHIK7zvBz1wzhvQt165C8eluuTjhuA8XdL4mR6xVEH17Y4d/mI8XXSNPM+D/p4SvUJbs
 hGHi0I0+mZ7KSRA==
X-Developer-Key: i=raspberrykan@stu.hqu.edu.cn; a=openpgp;
 fpr=C3774D9E82317016581F0C3D9A0D725BB122D507
X-Endpoint-Received: by B4 Relay for raspberrykan@stu.hqu.edu.cn/default with auth_id=2020
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stock device tree uses GPIO offset 0x56 (86) for the Wi-Fi
host-wake signal, corresponding to GPIOX_7.

However, the Meson GPIO interrupt controller uses a different
numbering scheme. According to Table III.22.9 (GPIO Interrupt
Sources) of the Amlogic S905X datasheet, GPIOX_0 through GPIOX_18
map to interrupt inputs 89 through 107.

Using GPIOX_7 directly as the interrupt specifier selects
GPIODV_27 instead of GPIOX_7.

Use interrupt input 96 to select GPIOX_7.

Fixes: 36f28822232a ("arm64: dts: amlogic: add Xiaomi Mi Box 4 support")
Link: https://dl.khadas.com/products/vim1/datasheet/s905x-datasheet-v0.3.pdf#page=94
Signed-off-by: YuChia-Kan <raspberrykan@stu.hqu.edu.cn>
---
 arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts b/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
index 3b293dc31..9a07e1b52 100644
--- a/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
+++ b/arch/arm64/boot/dts/amlogic/meson-gxlx-s905l-xiaomi-mibox4.dts
@@ -286,7 +286,8 @@ rtl8723ds: wifi@1 {
 		nvmem-cells = <&wifi_mac>;
 		nvmem-cell-names = "mac-address";
 		interrupt-parent = <&gpio_intc>;
-		interrupts = <GPIOX_7 IRQ_TYPE_LEVEL_HIGH>;
+		/* WLAN_HOST_WAKE on GPIOX_7 */
+		interrupts = <96 IRQ_TYPE_LEVEL_HIGH>;
 		interrupt-names = "host-wake";
 	};
 };

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-mibox4-fix-wifi-irq-50d78fa01043

Best regards,
--  
YuChia-Kan <raspberrykan@stu.hqu.edu.cn>

