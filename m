From: Will Martindale <wmartindale@gmail.com>
Date: Fri, 11 Dec 2026 10:14:50 -0800
Subject: [PATCH 2/2] arm64: dts: broadcom: bcm2712: rpi-5: Add bluetooth
 alias and local-bd-address
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-rpi5-wifi-bt-address-v1-2-63c92e781bb8@gmail.com>
References: <20261211-rpi5-wifi-bt-address-v1-0-63c92e781bb8@gmail.com>
In-Reply-To: <20261211-rpi5-wifi-bt-address-v1-0-63c92e781bb8@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Broadcom internal kernel review list <bcm-kernel-feedback-list@broadcom.com>
Cc: devicetree@vger.kernel.org, linux-rpi-kernel@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, Stefan Wahren <wahrenst@gmx.net>, 
 "Ivan T. Ivanov" <iivanov@suse.de>, 
 Andrea della Porta <andrea.porta@suse.com>, 
 Stanimir Varbanov <svarbanov@suse.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Phil Elwell <phil@raspberrypi.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 linux-kernel@vger.kernel.org, Will Martindale <wmartindale@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797012894; l=2214;
 i=wmartindale@gmail.com; s=20261211; h=from:subject:message-id;
 bh=KuCXTxmApCMunYCL6xbz+p81UEU45Pix+kdvFtnCEzs=;
 b=vFv4Odpdjuen7cgmY0464fvwMSW8T03cYoNac9nqvpaG2oPoTffzwGtt5yyG3ClsCJW0jfEVE
 gIn7UAktf80CkQX2h6rhfe/W1slvnOly1Y2Vgi/PA+YO23KMbShgzVr
X-Developer-Key: i=wmartindale@gmail.com; a=ed25519;
 pk=9AYVTFwIAYubaIQFzHClG/JF10FmJwR8KY7CJ9qkaFs=
X-Endpoint-Received: by B4 Relay for wmartindale@gmail.com/20261211 with auth_id=1846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Raspberry Pi bootloader passes the board's Bluetooth address to the
kernel in the local-bd-address property of the node that the bluetooth
alias points to. It fills in a property that is already there and does
not create one. The Raspberry Pi 5 device tree has neither the alias
nor the property, so the controller keeps the BCM4345C0 default
address, 43:45:C0:00:1F:AC, which is the same on every board.

Add the alias, and an all-zero local-bd-address for the bootloader to
fill in. An all-zero address is ignored, so nothing changes when the
property is left as it is.

The property is allowed in this node since "dt-bindings: bluetooth:
brcm: Allow a platform BD address". The address is used once btbcm
treats the BCM4345C0 default address as invalid ("Bluetooth: btbcm: Add
default address for BCM4345C0"). Without a local-bd-address that change
would leave the controller unconfigured on this board. Both changes are
in linux-next.

The all-zero property was part of the first posting of this node [1].
It was dropped when a review comment asked to, and because the binding
did not allow it then. It turns out to be needed: with the alias alone,
the bootloader (2025-05-08) adds no address. The Raspberry Pi kernel
tree (rpi-6.12.y) has both the alias and the property.

Link: https://lore.kernel.org/all/20240731062814.215833-8-iivanov@suse.de/ [1]
Signed-off-by: Will Martindale <wmartindale@gmail.com>
---
 arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
index 14cbdaa89..462dc0b12 100644
--- a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
+++ b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
@@ -11,6 +11,7 @@ / {
 	model = "Raspberry Pi 5";
 
 	aliases {
+		bluetooth = &bluetooth;
 		serial10 = &uart10;
 		wifi0 = &wifi;
 	};
@@ -239,6 +240,7 @@ &uarta {
 
 	bluetooth: bluetooth {
 		compatible = "brcm,bcm43438-bt";
+		local-bd-address = [00 00 00 00 00 00];
 		max-speed = <3000000>;
 		shutdown-gpios = <&gio 29 GPIO_ACTIVE_HIGH>;
 	};

-- 
2.56.1

