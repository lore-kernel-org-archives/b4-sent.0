From: Han Gao <gaohan@iscas.ac.cn>
Date: Fri, 01 Jan 2027 23:41:45 +0800
Subject: [PATCH] riscv: dts: spacemit: k3: Fix the GPIO register range
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-spacemit-k3-gpio-reg-v1-1-cf20c53e24c0@iscas.ac.cn>
X-B4-Tracking: v=1; b=H4sIADjJN2sC/x3MTQqAIBBA4avErBtQ+6OuEi3EJhsiE40IxLsnL
 b/FewkiBaYIU5Ug0MORL1cg6wrMrp0l5LUYlFCDkEJi9NrQyTceDVrPFway2HZakhHdqsYeSuo
 Dbfz+23nJ+QOFvkU5ZgAAAA==
X-Change-ID: 20270101-spacemit-k3-gpio-reg-45a1ec05d296
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Yixun Lan <dlan@kernel.org>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>
Cc: Han Gao <rabenda.cn@gmail.com>, devicetree@vger.kernel.org, 
 linux-riscv@lists.infradead.org, spacemit@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798818105; l=1382;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=tEcHp7HFr1KXC2iClM46kalJvfeWBP1ElyJ+HHNv09Q=;
 b=2nsJAriAGmuXub3DrPHmiDgf/6LsQuhuqXWp26mje3EhdB6KZkeu3kIxbCeMT/71WBkhcuzrz
 1C6/s6h8vc0AhntxsackdclzhBWwOwQYGU5+RhS2+edZEt7Mm3MQeky
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPIO controller occupies 0x800 bytes, but reg covers only 0x100 and
leaves out bank 3 at offset 0x100.

Fixes: 20b779268642 ("riscv: dts: spacemit: k3: add GPIO support")
Link: https://github.com/spacemit-com/docs-chip/blob/ac1d1b2c32f9aa82131684c261f76d834a5ca408/en/key_stone/k3/k3_docs/k3_usermanual/06_address_map.md#L96-L97
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
Boot-tested on K3 CoM260 IFX and Pico-ITX.

K1 fix: https://lore.kernel.org/r/20261219-fix-k1-gpio-reg-9addt5p1-v1-1-26595e1fa49a@gmail.com
---
 arch/riscv/boot/dts/spacemit/k3.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/riscv/boot/dts/spacemit/k3.dtsi b/arch/riscv/boot/dts/spacemit/k3.dtsi
index e89d2cc5ca8cc28a77e0024ea24bcc536e6a3188..596530ade346a78a68c861a5c37e235f6a16fb68 100644
--- a/arch/riscv/boot/dts/spacemit/k3.dtsi
+++ b/arch/riscv/boot/dts/spacemit/k3.dtsi
@@ -910,7 +910,7 @@ i2c6: i2c@d4018800 {
 
 		gpio: gpio@d4019000 {
 			compatible = "spacemit,k3-gpio";
-			reg = <0x0 0xd4019000 0x0 0x100>;
+			reg = <0x0 0xd4019000 0x0 0x800>;
 			clocks = <&syscon_apbc CLK_APBC_GPIO>,
 				 <&syscon_apbc CLK_APBC_GPIO_BUS>;
 			clock-names = "core", "bus";

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-spacemit-k3-gpio-reg-45a1ec05d296

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

