From: Han Gao <gaohan@iscas.ac.cn>
Date: Tue, 01 Dec 2026 05:21:35 +0800
Subject: [PATCH] riscv: dts: sophgo: sophgo-srd3-10: Increase PHY reset
 deassert delay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-srd3-10-phy-reset-v1-1-8ed7d97ee80c@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIAN7oDWsC/x3MPQqAMAxA4atIZgNtxd+riENto2ZRSUQU8e4Wx
 2947wElYVLosgeETlbe1gSbZxAWv86EHJPBGVdZZyyqxAKtwX25UUjpwNKPIdSNa2NbQup2oYm
 v/9kP7/sBvXpb/GMAAAA=
X-Change-ID: 20261201-srd3-10-phy-reset-5abcc7829d95
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>
Cc: Han Gao <rabenda.cn@gmail.com>, Chen Wang <unicorn_wang@outlook.com>, 
 devicetree@vger.kernel.org, sophgo@lists.linux.dev, 
 linux-riscv@lists.infradead.org, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796073701; l=1560;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=oLAnNr34IbrsmxU9nLjtzb5K5wYzXYPa8xqKvf/nxvw=;
 b=9HyVrg667FnUZouGTPjfklml7FEPF5SxmkEkhr3nFCyHZ5uPwT3KqKnEEJ24eUCtFD0+x6HQs
 qq92BtwjiFIDuDIrKTNwt8EHWIiq1I5DWgxmLrRbASXxlonCfRKn1rd
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The YT8531 PHY on SRD3-10 is not always ready 10 ms after its reset is
released. When phylib configures the RGMII delays at that point, MDIO
reads can still return 0xffff and the RX delay stays at its reset
value. After the interface is reopened, the link comes up at 1 Gbit/s
but received traffic is broken.

Increase reset-deassert-us to 50 ms so that the PHY is ready before its
registers are accessed.

Fixes: 2c7ef3dc129f ("riscv: dts: sophgo: sg2044: Add ethernet control device")
Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
Give the YT8531 PHY on SRD3-10 50 ms after reset deassertion so that
phylib can reliably program its RGMII delays.
---
 arch/riscv/boot/dts/sophgo/sg2044-sophgo-srd3-10.dts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/riscv/boot/dts/sophgo/sg2044-sophgo-srd3-10.dts b/arch/riscv/boot/dts/sophgo/sg2044-sophgo-srd3-10.dts
index 88ddc8e793f62b4119b2df92ba6357c8e6e75c46..f80e703356e4df13aa1e755f6fc4dcf3984bd832 100644
--- a/arch/riscv/boot/dts/sophgo/sg2044-sophgo-srd3-10.dts
+++ b/arch/riscv/boot/dts/sophgo/sg2044-sophgo-srd3-10.dts
@@ -47,7 +47,7 @@ phy0: phy@0 {
 			reg = <0>;
 			reset-gpios = <&porta 28 GPIO_ACTIVE_LOW>;
 			reset-assert-us = <10000>;
-			reset-deassert-us = <10000>;
+			reset-deassert-us = <50000>;
 			rx-internal-delay-ps = <2050>;
 		};
 	};

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261201-srd3-10-phy-reset-5abcc7829d95

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

