From: Joachim Eastwood <joachim.eastwood@gmail.com>
Date: Thu, 10 Dec 2026 21:59:13 +0100
Subject: [PATCH v4 2/2] arm64: dts: rockchip: enable hdmi sound on
 rk3588-h96-max-v58
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-dw-hdmi-qp-bridge_attach-v4-2-f68ba87b630a@gmail.com>
References: <20261210-dw-hdmi-qp-bridge_attach-v4-0-f68ba87b630a@gmail.com>
In-Reply-To: <20261210-dw-hdmi-qp-bridge_attach-v4-0-f68ba87b630a@gmail.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Alexey Charkov <alchark@gmail.com>, 
 Viktor Oreshkin <imselfish@stek29.rocks>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, 
 Joachim Eastwood <joachim.eastwood@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796936372; l=957;
 i=joachim.eastwood@gmail.com; s=20260701; h=from:subject:message-id;
 bh=SKGYqxTWn7Ux7tnnSZAkPm8WudMCdVuULW8gv5kLEjA=;
 b=Wd6DjteQpWvsmS9zOCgTfcFm41hEQglTM8DTsX0Jme7xN0Q4i2HsP4PflyShwu8HPY7MbvahL
 Xo9gtseLyEEAhX+FiiyHzU532oaqiaCfLMHDbY7bopRwnnL2eIjSN9T
X-Developer-Key: i=joachim.eastwood@gmail.com; a=ed25519;
 pk=ZN/8xWtdYaSd5oEfloYSZ1a+/ri0n0VZqjlEeHlbXFU=
X-Endpoint-Received: by B4 Relay for joachim.eastwood@gmail.com/20260701 with auth_id=846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable hdmi0_sound and i2s5_8ch to get sound over HDMI.

Signed-off-by: Joachim Eastwood <joachim.eastwood@gmail.com>
---
 arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
index 94fda3bbfbc69..8ae3469d8423b 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3588-h96-max-v58.dts
@@ -229,6 +229,10 @@ hdmi0_out_con: endpoint {
 	};
 };
 
+&hdmi0_sound {
+	status = "okay";
+};
+
 /* HDMI DDC bus fails on this board if Schmitt trigger is enabled on scl */
 &hdmim0_tx0_scl {
 	rockchip,pins = <4 RK_PB7 5 &pcfg_pull_none_drv_level_5>;
@@ -294,6 +298,10 @@ hym8563: rtc@51 {
 	};
 };
 
+&i2s5_8ch {
+	status = "okay";
+};
+
 &gmac1 {
 	clock_in_out = "output";
 	phy-handle = <&rgmii_phy1>;

-- 
2.56.1

