From: Ivan Pfarher <ipfarher@gmail.com>
Date: Thu, 03 Dec 2026 10:04:16 +0100
Subject: [PATCH v2 2/4] ARM: dts: allwinner: orangepi-zero-plus2: Fix USB
 peripheral mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-orangepi-zero-plus2-fixes-v2-2-286df6b782f4@gmail.com>
References: <20261203-orangepi-zero-plus2-fixes-v2-0-286df6b782f4@gmail.com>
In-Reply-To: <20261203-orangepi-zero-plus2-fixes-v2-0-286df6b782f4@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Ivan Pfarher <ipfarher@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796288655; l=1751;
 i=ipfarher@gmail.com; s=20261120; h=from:subject:message-id;
 bh=HS1PLINsjNp6sL9dAd3QAllTVgUUpIMuzkp+M5RZxj8=;
 b=kajVvhIjP3zUUAs6zwrEatJ6Ft5rEVmRIQ4Deh29ggPzL8zNMMvnrKJZxwhE79hfHenlRQ/UZ
 ML5V3ozqq3BCM0SeAtsZVhHEhiG0Y5OlouMjOrpaliHPjhWd9hnAQEL
X-Developer-Key: i=ipfarher@gmail.com; a=ed25519;
 pk=3DMYyz/xl+KRAx2TNGJpheG+5QUm7lqHhKXFqVu2TmY=
X-Endpoint-Received: by B4 Relay for ipfarher@gmail.com/20261120 with auth_id=1582
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The micro USB port is set to dr_mode = "peripheral" because it cannot
supply VBUS, but EHCI0/OHCI0, which share USB PHY 0 with the MUSB
controller, are enabled too. When they register, the USB core asks the
shared PHY for host mode and phy-sun4i-usb switches PHY 0 to host, so a
gadget never shows up on the host.

This is the same problem as on the H5 version of the board, which is
the same hardware with a different SoC. The port cannot work as a host
anyway, so drop EHCI0 and OHCI0.

Not tested on the H3 variant. The same change was tested on the H5
variant of the board (Linux 6.6.160), where g_cdc then enumerates on
the PC. Build-tested only against current mainline.

This problem was investigated, and the patch drafted, in an interactive
session with an AI coding assistant (Claude by Anthropic). The submitter
reviewed the change and ran the tests described above.

Fixes: 43aad09c7928 ("ARM: dts: orange-pi-zero-plus2: enable USB OTG port")
Signed-off-by: Ivan Pfarher <ipfarher@gmail.com>
---
 arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts | 8 --------
 1 file changed, 8 deletions(-)

diff --git a/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts b/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
index 852723e94..0ca7d8a9d 100644
--- a/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
+++ b/arch/arm/boot/dts/allwinner/sun8i-h3-orangepi-zero-plus2.dts
@@ -120,10 +120,6 @@
 	status = "okay";
 };
 
-&ehci0 {
-	status = "okay";
-};
-
 &hdmi {
 	status = "okay";
 };
@@ -168,10 +164,6 @@
 	status = "okay";
 };
 
-&ohci0 {
-	status = "okay";
-};
-
 &uart0 {
 	pinctrl-names = "default";
 	pinctrl-0 = <&uart0_pa_pins>;

-- 
2.43.0

