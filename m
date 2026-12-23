From: Will Martindale <wmartindale@gmail.com>
Date: Wed, 23 Dec 2026 15:49:07 -0800
Subject: [PATCH v2 2/2] arm64: dts: broadcom: bcm2712: rpi-5: Make
 Bluetooth address unique
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-rpi5-wifi-bt-address-v2-2-59039f70c480@gmail.com>
References: <20261223-rpi5-wifi-bt-address-v2-0-59039f70c480@gmail.com>
In-Reply-To: <20261223-rpi5-wifi-bt-address-v2-0-59039f70c480@gmail.com>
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
 linux-kernel@vger.kernel.org, Luciano Nery <luciano@lucianonery.dev>, 
 Simon Mikuda <simon.mikuda@streamunlimited.com>, 
 Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, Will Martindale <wmartindale@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798069753; l=1670;
 i=wmartindale@gmail.com; s=20261211; h=from:subject:message-id;
 bh=YhEVSRxSnv93Y2Y/Fiio6XdS78X0PCEGvPYm/x+hvjo=;
 b=97szJvg7lGijPJlypLYLbhad/r1fYM1uTANilZrVPs65RC7w7Ou6HleEOXEBCsO2F/UX/BzIW
 4eoKydAO3FxA1YJv/huGwweMKFF49FaoV02QOwrJZk2juljHXXI3M1B
X-Developer-Key: i=wmartindale@gmail.com; a=ed25519;
 pk=9AYVTFwIAYubaIQFzHClG/JF10FmJwR8KY7CJ9qkaFs=
X-Endpoint-Received: by B4 Relay for wmartindale@gmail.com/20261211 with auth_id=1846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit e0658261d1d2 ("Bluetooth: btbcm: Add default address for
BCM4345C0") the kernel no longer uses the controller's default address,
which is the same on every board, and without an address from the
device tree BlueZ lists no controller on the Raspberry Pi 5.

The bootloader passes the board's own address in local-bd-address, but
only fills in a property that is already there, in the node that the
unnumbered bluetooth alias points to (it does not follow bluetooth0).
The property was in the first posting of this node [1] and was dropped
in review.

Link: https://lore.kernel.org/all/20240731062814.215833-8-iivanov@suse.de/ [1]
Fixes: e0658261d1d2 ("Bluetooth: btbcm: Add default address for BCM4345C0")
Tested-by: Luciano Nery <luciano@lucianonery.dev>
Signed-off-by: Will Martindale <wmartindale@gmail.com>
---
 arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
index 6c5bd1016..aab52d53d 100644
--- a/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
+++ b/arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi
@@ -11,6 +11,7 @@ / {
 	model = "Raspberry Pi 5";
 
 	aliases {
+		bluetooth = &bluetooth;
 		serial10 = &uart10;
 		wifi0 = &wifi;
 	};
@@ -240,6 +241,8 @@ &uarta {
 
 	bluetooth: bluetooth {
 		compatible = "brcm,bcm43438-bt";
+		/* BD address will be overwritten by the bootloader */
+		local-bd-address = [00 00 00 00 00 00];
 		max-speed = <3000000>;
 		shutdown-gpios = <&gio 29 GPIO_ACTIVE_HIGH>;
 	};

-- 
2.56.1

