From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:15 -0800
Subject: [PATCH 09/10] rockchip: binman: Emit u-boot-rockchip-maskrom.bin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-9-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=2906;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=NQoukw7LBT8CDhxElcjyiLKUNdHoyZOR0yshiay4hic=;
 b=dVQm6yRZHpl4ry19lqxAnWsp53S5xApMFW13397nRkK70RSo+KmQhCvbqwBbQfEdzlSTAcmUT
 hTPXZUql4z2BHqKMuREFPkI+YHL1lpY7+2ftkzPgbeFuYtVO59/5buq
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With ROCKCHIP_MASKROM_IMAGE, binman builds the raw MaskROM stages
u-boot-rockchip-usb471.bin and u-boot-rockchip-usb472.bin. Also wrap
them in u-boot-rockchip-maskrom.bin, an RKBOOT image that
"rkdeveloptool db" can load directly.

Move the two stage definitions into templates so both images share
them, and document the new image in doc/board/rockchip/rockchip.rst.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 arch/arm/dts/rockchip-u-boot.dtsi | 35 ++++++++++++++++++++++++++++++-----
 doc/board/rockchip/rockchip.rst   | 13 +++++++++++++
 2 files changed, 43 insertions(+), 5 deletions(-)

diff --git a/arch/arm/dts/rockchip-u-boot.dtsi b/arch/arm/dts/rockchip-u-boot.dtsi
index 4ba6a87e78a..fd885b6e94c 100644
--- a/arch/arm/dts/rockchip-u-boot.dtsi
+++ b/arch/arm/dts/rockchip-u-boot.dtsi
@@ -228,9 +228,7 @@
 #endif /* CONFIG_ROCKCHIP_SPI_IMAGE */
 
 #ifdef CONFIG_ROCKCHIP_MASKROM_IMAGE
-	simple-bin-usb471 {
-		filename = "u-boot-rockchip-usb471.bin";
-
+	usb471_template: template-usb471 {
 #ifdef CONFIG_ROCKCHIP_EXTERNAL_TPL
 		rockchip-tpl {
 		};
@@ -241,8 +239,7 @@
 #endif
 	};
 
-	simple-bin-usb472 {
-		filename = "u-boot-rockchip-usb472.bin";
+	usb472_template: template-usb472 {
 		pad-byte = <0x00>;
 
 		u-boot-spl {
@@ -260,6 +257,34 @@
 		};
 		};
 	};
+
+	simple-bin-usb471 {
+		filename = "u-boot-rockchip-usb471.bin";
+		insert-template = <&usb471_template>;
+	};
+
+	simple-bin-usb472 {
+		filename = "u-boot-rockchip-usb472.bin";
+		insert-template = <&usb472_template>;
+	};
+
+	simple-bin-maskrom {
+		filename = "u-boot-rockchip-maskrom.bin";
+
+		rockchip-rkboot {
+			chip = CONFIG_SYS_SOC;
+
+			code471 {
+				type = "section";
+				insert-template = <&usb471_template>;
+			};
+
+			code472 {
+				type = "section";
+				insert-template = <&usb472_template>;
+			};
+		};
+	};
 #endif /* CONFIG_ROCKCHIP_MASKROM_IMAGE */
 };
 #endif /* CONFIG_SPL */
diff --git a/doc/board/rockchip/rockchip.rst b/doc/board/rockchip/rockchip.rst
index dd53a651c62..db9e0de2b0c 100644
--- a/doc/board/rockchip/rockchip.rst
+++ b/doc/board/rockchip/rockchip.rst
@@ -357,6 +357,19 @@ cannot locate any boot firmware and falls back into Mask ROM mode:
 * NAND: connect pin 8 and 9 of the NAND flash with a needle.
 * eMMC: connect the clock line to ground.
 
+Booting U-Boot in Mask ROM mode
+^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
+
+When ``CONFIG_ROCKCHIP_MASKROM_IMAGE`` is enabled (e.g. via
+``board/rockchip/rockchip-ramboot.config``), binman emits both the raw
+``u-boot-rockchip-usb471.bin`` / ``u-boot-rockchip-usb472.bin`` stages
+and a combined ``u-boot-rockchip-maskrom.bin`` RKBOOT container that can
+be booted directly into RAM using ``rkdeveloptool``:
+
+.. code-block:: bash
+
+        rkdeveloptool db u-boot-rockchip-maskrom.bin
+
 Flashing
 --------
 

-- 
2.56.1

