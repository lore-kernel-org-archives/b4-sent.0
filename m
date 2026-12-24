From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 00:19:38 +0800
Subject: [PATCH v2 1/5] arm64: dts: rockchip: Mark RK806 as
 system-power-controller on Cool Pi CM5
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-coolpi-genbook-dts-v2-1-ecb1fac4b5aa@vip.qq.com>
References: <20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com>
In-Reply-To: <20261225-b4-coolpi-genbook-dts-v2-0-ecb1fac4b5aa@vip.qq.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Andy Yan <andyshrk@163.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129179; l=1057;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=vH8a+Xbju4GW9A57X/aZ+0DfLAnQ3fi/AegZyH1XOyo=;
 b=jYl8/++/W0NiUgLOI5ncZ5AnYLVowEG1gfg8s2yPFIzcynma4HLtCk87C5R0hcW/uQpidEwh/
 4tIEPgZDmgnBNK5PWKTCFFV97fWu3YnAMNZMN672YiRWNWb9ViYvCKb
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the missing system-power-controller property to the RK806 PMIC
node on the Cool Pi CM5 SoM.

Without this property, drivers/mfd/rk8xx-core.c does not register the
rk808_power_off handler (RK806_SYS_CFG3 DEV_OFF), causing software
poweroff on Cool Pi CM5 boards to fall back to PSCI and reboot instead
of powering off.

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
 arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi b/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi
index 48aeb222c..1791de390 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi
+++ b/arch/arm64/boot/dts/rockchip/rk3588-coolpi-cm5.dtsi
@@ -352,6 +352,7 @@ pmic@0 {
 		pinctrl-0 = <&pmic_pins>, <&rk806_dvs1_null>,
 			    <&rk806_dvs2_null>, <&rk806_dvs3_null>;
 		spi-max-frequency = <1000000>;
+		system-power-controller;
 		vcc1-supply = <&vcc5v0_sys>;
 		vcc2-supply = <&vcc5v0_sys>;
 		vcc3-supply = <&vcc5v0_sys>;

-- 
Git-157)

