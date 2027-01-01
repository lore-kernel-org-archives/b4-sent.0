From: Albert Wong <nanami@yosoro.hk>
Date: Fri, 01 Jan 2027 18:14:25 +0800
Subject: [PATCH 3/3] riscv: dts: canaan: k230: Add SAR ADC node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-k230-adc-v1-v1-3-44bda47fdd35@yosoro.hk>
References: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
In-Reply-To: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
To: Albert Wong <nanami@yosoro.hk>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Conor Dooley <conor@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798798472; l=968;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=PXHi3RMJkfuMuKxLoddXpkbJ753KIKKLhfdkJAagTeM=;
 b=tWlBKqxa4eqgHhWBpnWcXXS5aKKK858O8V+P384fqdTHRjH2BZonZSrHaXAnw61rh/Xa05tZa
 UmlYYUPiO/eAzZDFrwwCSkWhPDiga2NI9aWsJ9/+sju8+pBE25Irk+Q
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the low-speed SAR ADC node (adc@9140d000) to the Canaan Kendryte
K230 SoC Device Tree.

Signed-off-by: Albert Wong <nanami@yosoro.hk>
---
 arch/riscv/boot/dts/canaan/k230.dtsi | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/arch/riscv/boot/dts/canaan/k230.dtsi b/arch/riscv/boot/dts/canaan/k230.dtsi
index 6dcb628a9..ba82f3c98 100644
--- a/arch/riscv/boot/dts/canaan/k230.dtsi
+++ b/arch/riscv/boot/dts/canaan/k230.dtsi
@@ -163,5 +163,19 @@ uart4: serial@91404000 {
 			resets = <&rst RST_UART4>;
 			status = "disabled";
 		};
+
+		adc: adc@9140d000 {
+			compatible = "canaan,k230-adc";
+			reg = <0x0 0x9140d000 0x0 0x1000>;
+			clocks = <&sysclk K230_LS_ADC_APB_GATE>,
+				 <&sysclk K230_LS_ADC_RATE>;
+			clock-names = "apb", "adc";
+			resets = <&rst RST_ADC_APB>,
+				 <&rst RST_ADC>;
+			reset-names = "apb", "adc";
+			#io-channel-cells = <1>;
+
+			status = "disabled";
+		};
 	};
 };

-- 
2.56.1

