From: Joachim Eastwood <joachim.eastwood@gmail.com>
Date: Sat, 12 Dec 2026 15:24:59 +0100
Subject: [PATCH v5 2/3] arm64: dts: rockchip: fix hdmi ddc on
 rk3588-h96-max-v58
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dw-hdmi-qp-bridge_attach-v5-2-7cd2428bc15c@gmail.com>
References: <20261212-dw-hdmi-qp-bridge_attach-v5-0-7cd2428bc15c@gmail.com>
In-Reply-To: <20261212-dw-hdmi-qp-bridge_attach-v5-0-7cd2428bc15c@gmail.com>
To: Heiko Stuebner <heiko@sntech.de>, Linus Walleij <linusw@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-gpio@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797085527; l=1938;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=gTlPiMKl/o/PTENDLbx88v/A2hpVzJQXplKy4i3EOOA=;
 b=4S4dwyf6nmnnVjLbUdfjsuocl9RfCffRDCHKyw0mjR7VLNNEwjx/6RRamdKjv66vqZ4Ymyf/2
 oe7mipSoD3iAT97i23gUDxALoxPIji7KIJoY1IxeEKNhS19qZMGsZIn
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix HDMI EDID reading by removing Schmitt trigger input on DDC SCL pin.
With Schmitt trigger disabled reading EDID works fine on two tested TVs.
Exactly why this is necessary for this board is not known. But there
must be some kinda design flaw and/or signal integrity issue.

Fixes: b53864811b35 ("arm64: dts: rockchip: Add H96 Max V58 TV Box based on RK3588 SoC")
Tested-by: Viktor Oreshkin <imselfish@stek29.rocks>
Suggested-by: Viktor Oreshkin <imselfish@stek29.rocks>
Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts | 5 +++++
 arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi  | 7 +++++++
 2 files changed, 12 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
index e869f7ecf93ce..437e89c3a8a52 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
@@ -229,6 +229,11 @@ hdmi0_out_con: endpoint {
 	};
 };
 
+/* HDMI DDC bus fails on this board if Schmitt trigger is enabled on scl */
+&hdmim0_tx0_scl {
+	rockchip,pins = <4 RK_PB7 5 &pcfg_pull_none_drv_level_5_no_smt>;
+};
+
 &hdptxphy0 {
 	status = "okay";
 };
diff --git a/arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi b/arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi
index b0475b7c655ae..8e4d3ba3ca114 100644
--- a/arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi
+++ b/arch/arm64/boot/dts/rockchip/rockchip-pinconf.dtsi
@@ -367,6 +367,13 @@ pcfg_pull_none_drv_level_5_smt: pcfg-pull-none-drv-level-5-smt {
 		input-schmitt-enable;
 	};
 
+	/omit-if-no-ref/
+	pcfg_pull_none_drv_level_5_no_smt: pcfg-pull-none-drv-level-5-no-smt {
+		bias-disable;
+		drive-strength = <5>;
+		input-schmitt-disable;
+	};
+
 	/omit-if-no-ref/
 	pcfg_output_high: pcfg-output-high {
 		output-high;

-- 
2.56.1

