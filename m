From: Myria Sarvay <myrialsarvay@gmail.com>
Date: Wed, 09 Dec 2026 14:50:13 +1100
Subject: [PATCH] arm64: dts: apple: t8112-j473: Add wlan/bt PCIe device
 nodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-m2-mac-mini-wifi-v1-1-6a2e0c0e7783@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2hHa+ORXDIsyDDLGAnaKmhD+3
 SouT3LuuTMoB2GFMpsh8FNUhj6B2WRAneuvjNIkBlvYg7HFCb1F7wi99IIvaQWNseddTeeCbAt
 pNgZu5f1LXqqVdapvTPHb+RuBH1P6iqsGtVNGGryXWGZOXSe5G8c7ow6UNxGP2z1Uy/IBclRdt
 K4AAAA=
X-Change-ID: 20261208-m2-mac-mini-wifi-11294bc90c2f
To: Sven Peter <sven@kernel.org>, Janne Grunau <j@jannau.net>, 
 Neal Gompa <neal@gompa.dev>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: asahi@lists.linux.dev, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Myria Sarvay <myrialsarvay@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1590;
 i=myrialsarvay@gmail.com; h=from:subject:message-id;
 bh=O6nyZgs6d0LQYMlUARYenIDZI5mvogk0GTtflfa/KBU=;
 b=owJ4nJvAy8zAJRbk4iixYu2/l4yn1ZIYsiXOf915Wz9woVlamfyFb1++3NzPca7yn0z7jz2Wl
 Sb/4pM/ce/sKGVhEONikBVTZNE3TdOezNZwqXSZ6xaYOaxMIEMYuDgFYCJGixkZplZ5+TxY0BJr
 4pX7kevQjrw8g67SshmrDKylnXlY20+fY2S4Yp+1sqBpGcOa7s233DVfWv1XOiflIXEl7Iiv8B+
 bW+0sACzaSko=
X-Developer-Key: i=myrialsarvay@gmail.com; a=openpgp;
 fpr=2F35662B930680D275A645B452444118A8ADFEE9
X-Endpoint-Received: by B4 Relay for myrialsarvay@gmail.com/default with auth_id=1027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Janne Grunau <j@jannau.net>

Add the PCIe WIFI and Bluetooth nodes to the M2 Mac Mini devicetree.

Signed-off-by: Janne Grunau <j@jannau.net>
Co-developed-by: Myria Sarvay <myrialsarvay@gmail.com>
Signed-off-by: Myria Sarvay <myrialsarvay@gmail.com>
---
This wasn't sent earlier, as it uses the BCM7388 wifi card, support for
which was only added recently.
---
 arch/arm64/boot/dts/apple/t8112-j473.dts | 19 +++++++++++++++++++
 1 file changed, 19 insertions(+)

diff --git a/arch/arm64/boot/dts/apple/t8112-j473.dts b/arch/arm64/boot/dts/apple/t8112-j473.dts
index 105a9d118980..3c18f686ea9c 100644
--- a/arch/arm64/boot/dts/apple/t8112-j473.dts
+++ b/arch/arm64/boot/dts/apple/t8112-j473.dts
@@ -18,7 +18,9 @@ / {
 	chassis-type = "desktop";
 
 	aliases {
+		bluetooth0 = &bluetooth0;
 		ethernet0 = &ethernet0;
+		wifi0 = &wifi0;
 	};
 };
 
@@ -48,6 +50,23 @@ &ps_disp0_fe {
  */
 &port00 {
 	bus-range = <1 1>;
+
+	wifi0: wifi@0,0 {
+		compatible = "pci14e4,4434";
+		reg = <0x10000 0x0 0x0 0x0 0x0>;
+		/* To be filled by the loader */
+		local-mac-address = [00 10 18 00 00 10];
+		apple,antenna-sku = "XX";
+		brcm,board-type = "apple,miyake";
+	};
+
+	bluetooth0: bluetooth@0,1 {
+		compatible = "pci14e4,5f72";
+		reg = <0x10100 0x0 0x0 0x0 0x0>;
+		/* To be filled by the loader */
+		local-bd-address = [00 00 00 00 00 00];
+		brcm,board-type = "apple,miyake";
+	};
 };
 
 &port01 {

---
base-commit: ec881cf8b4bbf8b82d08cd8417e5657ed5bf8ee7
change-id: 20261208-m2-mac-mini-wifi-11294bc90c2f

Best regards,
--  
Myria Sarvay <myrialsarvay@gmail.com>

