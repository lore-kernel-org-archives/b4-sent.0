From: Will Martindale <wmartindale@gmail.com>
Date: Fri, 11 Dec 2026 10:14:49 -0800
Subject: [PATCH 1/2] arm64: dts: broadcom: bcm2712: rpi-5: Add wifi0 alias
 and local-mac-address
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-rpi5-wifi-bt-address-v1-1-63c92e781bb8@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797012894; l=2128;
 i=wmartindale@gmail.com; s=20261211; h=from:subject:message-id;
 bh=W1FMSVD5iP1ekM7NSr+dYMwUOXPfqkIu//uimgUc5wM=;
 b=PDgscJK9qZeiRQNx5jqa05V4BgVMEqVgy9wpXr28fzGXi+D6xRiiDp9d9OVjXe4IPma55tHxx
 7oeerSujZYiCzl3KktlRdgeTnV/9aLgFqyZFzGCnjencfvM6ikHXwjp
X-Developer-Key: i=wmartindale@gmail.com; a=ed25519;
 pk=9AYVTFwIAYubaIQFzHClG/JF10FmJwR8KY7CJ9qkaFs=
X-Endpoint-Received: by B4 Relay for wmartindale@gmail.com/20261211 with auth_id=1846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Raspberry Pi bootloader passes the board's Wi-Fi address to the
kernel in the local-mac-address property of the node that the wifi0
alias points to, as it does for ethernet0. It fills in a property that
is already there and does not create one. The Raspberry Pi 5 device
tree has neither the alias nor the property, so no address is passed.

brcmfmac then falls back to the macaddr= line of the NVRAM file that
linux-firmware provides for this board
(brcmfmac43455-sdio.raspberrypi,4-model-b.txt), and every Raspberry
Pi 5 comes up with the same Wi-Fi address, b8:27:eb:74:f2:6c.

Add the alias, and an all-zero local-mac-address for the bootloader to
fill in, as rp1-common.dtsi already has for the Ethernet controller.
The interface then comes up with the board's own address. An all-zero
address is ignored, so nothing changes when the property is left as it
is.

The all-zero property was part of the first posting of this node [1]
and was dropped when a review comment asked to. It turns out to be
needed: with the alias alone, the bootloader (2025-05-08) adds no
address and the interface keeps b8:27:eb:74:f2:6c. The Raspberry Pi
kernel tree (rpi-6.12.y) has both the alias and the property.

Link: https://lore.kernel.org/all/20240731062814.215833-7-iivanov@suse.de/ [1]
Fixes: 55ec7b1b9726 ("arm64: dts: broadcom: bcm2712: Add second SDHCI controller node")
Signed-off-by: Will Martindale <wmartindale@gmail.com>
---
 arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
index d81498fd5..14cbdaa89 100644
--- a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
+++ b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
@@ -12,6 +12,7 @@ / {
 
 	aliases {
 		serial10 = &uart10;
+		wifi0 = &wifi;
 	};
 
 	chosen: chosen {
@@ -225,6 +226,7 @@ &sdio2 {
 	wifi: wifi@1 {
 		reg = <1>;
 		compatible = "brcm,bcm4329-fmac";
+		local-mac-address = [00 00 00 00 00 00];
 	};
 };
 

-- 
2.56.1

