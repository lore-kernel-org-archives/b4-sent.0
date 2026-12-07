From: Joachim Eastwood <joachim.eastwood@gmail.com>
Date: Mon, 07 Dec 2026 22:57:15 +0100
Subject: [PATCH v3 1/2] arm64: dts: rockchip: fix hdmi ddc on
 rk3588-h96-max-v58
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-dw-hdmi-qp-bridge_attach-v3-1-088dda295def@gmail.com>
References: <20261207-dw-hdmi-qp-bridge_attach-v3-0-088dda295def@gmail.com>
In-Reply-To: <20261207-dw-hdmi-qp-bridge_attach-v3-0-088dda295def@gmail.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796680676; l=1223;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=D+PA1ucHCPIbbLcTZWRrR97EKL2p8oPOO8tOdskWUKE=;
 b=LdTApzJVWTt0B+bUT4ZTlYjrOD9SyM9X4mhdXiGrS554p6uXt1VJ7r5Wmxw50TtyYB5ZXkSqN
 I2X1En73m8wC/AbD3NG2sD5hLuI6yWoWc4OLFhWPvvePKXPimmnJjKR
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix HDMI EDID reading by enabling pull-ups on DDC SCL and SDA pins. With
pull-ups enabled reading EDID works fine on two tested TVs. Exactly why
this is necessary for this board is not known. But there must be some
kinda design flaw.

Fixes: b53864811b35 ("arm64: dts: rockchip: Add H96 Max V58 TV Box based on RK3588 SoC")
Suggested-by: Viktor Oreshkin <imselfish@stek29.rocks>
Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
index e869f7ecf93ce..8833d04480da5 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
@@ -348,6 +348,14 @@ hdmi {
 		hdmi0_tx_on_h: hdmi0-tx-on-h {
 			rockchip,pins = <4 RK_PB1 RK_FUNC_GPIO &pcfg_pull_none>;
 		};
+
+		hdmim0_tx0_scl: hdmim0-tx0-scl {
+			rockchip,pins = <4 RK_PB7 5 &pcfg_pull_up_drv_level_5>;
+		};
+
+		hdmim0_tx0_sda: hdmim0-tx0-sda {
+			rockchip,pins = <4 RK_PC0 5 &pcfg_pull_up_drv_level_1>;
+		};
 	};
 
 	hym8563 {

-- 
2.56.1

