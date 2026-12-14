From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 17:58:58 +0800
Subject: [PATCH 1/6] riscv: dts: sophgo: sg2042: Fix the size of the ACLINT
 MTIMER registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-stimer-v1-1-1b6fd4be939c@iscas.ac.cn>
References: <20261214-b4-sg2042-stimer-v1-0-1b6fd4be939c@iscas.ac.cn>
In-Reply-To: <20261214-b4-sg2042-stimer-v1-0-1b6fd4be939c@iscas.ac.cn>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Arnd Bergmann <arnd@arndb.de>, 
 Guo Ren <guoren@kernel.org>, Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Han Gao <gaohan@iscas.ac.cn>, 
 Peter Zijlstra <peterz@infradead.org>
Cc: Chen Wang <unicorn_wang@outlook.com>, 
 Inochi Amaoto <inochiama@outlook.com>, devicetree@vger.kernel.org, 
 linux-riscv@lists.infradead.org, sophgo@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=7118;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=yaVmqSmNCjIRT4Yi+Bk+PH7cQ1gHKxie+ZATK6yiIq0=;
 b=17jqKtLvCJx78rqUWePRWMAdtXxOogJO5p+AeUnbmOSUsyJsGQq2PEMTkHXk/QivvNxCmkNp1
 /DEQxHLVTiLA2mAAuJCta5fVETeeydAKVe7E55Az/DhwvcY0tskl+vk
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MTIMER registers of each SG2042 CLINT timer bank end at offset
0xbfff, but the nodes extend to 0xffff and include the supervisor
interrupt and timer registers. Set the size to 0x8000.

Fixes: 1f4a994be2c3 ("riscv: dts: sophgo: separate sg2042 mtime and mtimecmp to fit aclint format")
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi | 32 ++++++++++++++---------------
 1 file changed, 16 insertions(+), 16 deletions(-)

diff --git a/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi b/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
index fd8906b313d2eb94376efc083d9655a97fdb89a3..d084f0a424fe234877943cf9e3dd6a04ebd25e7d 100644
--- a/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
+++ b/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
@@ -2336,7 +2336,7 @@ clint_mswi: interrupt-controller@7094000000 {
 
 		clint_mtimer0: timer@70ac004000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac004000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac004000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu0_intc 7>,
 					      <&cpu1_intc 7>,
@@ -2346,7 +2346,7 @@ clint_mtimer0: timer@70ac004000 {
 
 		clint_mtimer1: timer@70ac014000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac014000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac014000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu4_intc 7>,
 					      <&cpu5_intc 7>,
@@ -2356,7 +2356,7 @@ clint_mtimer1: timer@70ac014000 {
 
 		clint_mtimer2: timer@70ac024000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac024000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac024000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu8_intc 7>,
 					      <&cpu9_intc 7>,
@@ -2366,7 +2366,7 @@ clint_mtimer2: timer@70ac024000 {
 
 		clint_mtimer3: timer@70ac034000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac034000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac034000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu12_intc 7>,
 					      <&cpu13_intc 7>,
@@ -2376,7 +2376,7 @@ clint_mtimer3: timer@70ac034000 {
 
 		clint_mtimer4: timer@70ac044000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac044000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac044000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu16_intc 7>,
 					      <&cpu17_intc 7>,
@@ -2386,7 +2386,7 @@ clint_mtimer4: timer@70ac044000 {
 
 		clint_mtimer5: timer@70ac054000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac054000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac054000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu20_intc 7>,
 					      <&cpu21_intc 7>,
@@ -2396,7 +2396,7 @@ clint_mtimer5: timer@70ac054000 {
 
 		clint_mtimer6: timer@70ac064000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac064000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac064000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu24_intc 7>,
 					      <&cpu25_intc 7>,
@@ -2406,7 +2406,7 @@ clint_mtimer6: timer@70ac064000 {
 
 		clint_mtimer7: timer@70ac074000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac074000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac074000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu28_intc 7>,
 					      <&cpu29_intc 7>,
@@ -2416,7 +2416,7 @@ clint_mtimer7: timer@70ac074000 {
 
 		clint_mtimer8: timer@70ac084000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac084000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac084000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu32_intc 7>,
 					      <&cpu33_intc 7>,
@@ -2426,7 +2426,7 @@ clint_mtimer8: timer@70ac084000 {
 
 		clint_mtimer9: timer@70ac094000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac094000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac094000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu36_intc 7>,
 					      <&cpu37_intc 7>,
@@ -2436,7 +2436,7 @@ clint_mtimer9: timer@70ac094000 {
 
 		clint_mtimer10: timer@70ac0a4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0a4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0a4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu40_intc 7>,
 					      <&cpu41_intc 7>,
@@ -2446,7 +2446,7 @@ clint_mtimer10: timer@70ac0a4000 {
 
 		clint_mtimer11: timer@70ac0b4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0b4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0b4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu44_intc 7>,
 					      <&cpu45_intc 7>,
@@ -2456,7 +2456,7 @@ clint_mtimer11: timer@70ac0b4000 {
 
 		clint_mtimer12: timer@70ac0c4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0c4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0c4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu48_intc 7>,
 					      <&cpu49_intc 7>,
@@ -2466,7 +2466,7 @@ clint_mtimer12: timer@70ac0c4000 {
 
 		clint_mtimer13: timer@70ac0d4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0d4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0d4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu52_intc 7>,
 					      <&cpu53_intc 7>,
@@ -2476,7 +2476,7 @@ clint_mtimer13: timer@70ac0d4000 {
 
 		clint_mtimer14: timer@70ac0e4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0e4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0e4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu56_intc 7>,
 					      <&cpu57_intc 7>,
@@ -2486,7 +2486,7 @@ clint_mtimer14: timer@70ac0e4000 {
 
 		clint_mtimer15: timer@70ac0f4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
-			reg = <0x00000070 0xac0f4000 0x00000000 0x0000c000>;
+			reg = <0x00000070 0xac0f4000 0x00000000 0x00008000>;
 			reg-names = "mtimecmp";
 			interrupts-extended = <&cpu60_intc 7>,
 					      <&cpu61_intc 7>,

-- 
2.47.3

