From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 17:59:03 +0800
Subject: [PATCH 6/6] riscv: dts: sophgo: sg2042: Add ACLINT supervisor
 timer compare registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-stimer-v1-6-1b6fd4be939c@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=9883;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=ZgFnvRYvlrTZgPajWjvm2uOX3WLXz8Vh+TkD8cGZjIc=;
 b=6y39ld9hSy2uOr+zCIk+9AJXf4kra6zuCaVS17qTyv/QYeSK/k94J0YCDe7vWz0807yBqCg2E
 sabSRrcDMABDqkDcyU7qJ7bUhKz/F/eQYSlI3iWjWr2cONmFxFLU+4m
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the supervisor timer compare registers of the 16 SG2042 clusters,
at offset 0xd000 of each CLINT timer bank.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi | 144 ++++++++++++++++++++++++++++
 1 file changed, 144 insertions(+)

diff --git a/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi b/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
index d084f0a424fe234877943cf9e3dd6a04ebd25e7d..62c56eb006cc2c565da2a5b46870e9ae85c8bc3b 100644
--- a/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
+++ b/arch/riscv/boot/dts/sophgo/sg2042-cpus.dtsi
@@ -2344,6 +2344,15 @@ clint_mtimer0: timer@70ac004000 {
 					      <&cpu3_intc 7>;
 		};
 
+		clint_stimer0: timer@70ac00d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac00d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu0_intc 5>,
+					      <&cpu1_intc 5>,
+					      <&cpu2_intc 5>,
+					      <&cpu3_intc 5>;
+		};
+
 		clint_mtimer1: timer@70ac014000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac014000 0x00000000 0x00008000>;
@@ -2354,6 +2363,15 @@ clint_mtimer1: timer@70ac014000 {
 					      <&cpu7_intc 7>;
 		};
 
+		clint_stimer1: timer@70ac01d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac01d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu4_intc 5>,
+					      <&cpu5_intc 5>,
+					      <&cpu6_intc 5>,
+					      <&cpu7_intc 5>;
+		};
+
 		clint_mtimer2: timer@70ac024000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac024000 0x00000000 0x00008000>;
@@ -2364,6 +2382,15 @@ clint_mtimer2: timer@70ac024000 {
 					      <&cpu11_intc 7>;
 		};
 
+		clint_stimer2: timer@70ac02d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac02d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu8_intc 5>,
+					      <&cpu9_intc 5>,
+					      <&cpu10_intc 5>,
+					      <&cpu11_intc 5>;
+		};
+
 		clint_mtimer3: timer@70ac034000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac034000 0x00000000 0x00008000>;
@@ -2374,6 +2401,15 @@ clint_mtimer3: timer@70ac034000 {
 					      <&cpu15_intc 7>;
 		};
 
+		clint_stimer3: timer@70ac03d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac03d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu12_intc 5>,
+					      <&cpu13_intc 5>,
+					      <&cpu14_intc 5>,
+					      <&cpu15_intc 5>;
+		};
+
 		clint_mtimer4: timer@70ac044000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac044000 0x00000000 0x00008000>;
@@ -2384,6 +2420,15 @@ clint_mtimer4: timer@70ac044000 {
 					      <&cpu19_intc 7>;
 		};
 
+		clint_stimer4: timer@70ac04d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac04d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu16_intc 5>,
+					      <&cpu17_intc 5>,
+					      <&cpu18_intc 5>,
+					      <&cpu19_intc 5>;
+		};
+
 		clint_mtimer5: timer@70ac054000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac054000 0x00000000 0x00008000>;
@@ -2394,6 +2439,15 @@ clint_mtimer5: timer@70ac054000 {
 					      <&cpu23_intc 7>;
 		};
 
+		clint_stimer5: timer@70ac05d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac05d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu20_intc 5>,
+					      <&cpu21_intc 5>,
+					      <&cpu22_intc 5>,
+					      <&cpu23_intc 5>;
+		};
+
 		clint_mtimer6: timer@70ac064000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac064000 0x00000000 0x00008000>;
@@ -2404,6 +2458,15 @@ clint_mtimer6: timer@70ac064000 {
 					      <&cpu27_intc 7>;
 		};
 
+		clint_stimer6: timer@70ac06d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac06d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu24_intc 5>,
+					      <&cpu25_intc 5>,
+					      <&cpu26_intc 5>,
+					      <&cpu27_intc 5>;
+		};
+
 		clint_mtimer7: timer@70ac074000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac074000 0x00000000 0x00008000>;
@@ -2414,6 +2477,15 @@ clint_mtimer7: timer@70ac074000 {
 					      <&cpu31_intc 7>;
 		};
 
+		clint_stimer7: timer@70ac07d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac07d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu28_intc 5>,
+					      <&cpu29_intc 5>,
+					      <&cpu30_intc 5>,
+					      <&cpu31_intc 5>;
+		};
+
 		clint_mtimer8: timer@70ac084000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac084000 0x00000000 0x00008000>;
@@ -2424,6 +2496,15 @@ clint_mtimer8: timer@70ac084000 {
 					      <&cpu35_intc 7>;
 		};
 
+		clint_stimer8: timer@70ac08d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac08d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu32_intc 5>,
+					      <&cpu33_intc 5>,
+					      <&cpu34_intc 5>,
+					      <&cpu35_intc 5>;
+		};
+
 		clint_mtimer9: timer@70ac094000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac094000 0x00000000 0x00008000>;
@@ -2434,6 +2515,15 @@ clint_mtimer9: timer@70ac094000 {
 					      <&cpu39_intc 7>;
 		};
 
+		clint_stimer9: timer@70ac09d000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac09d000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu36_intc 5>,
+					      <&cpu37_intc 5>,
+					      <&cpu38_intc 5>,
+					      <&cpu39_intc 5>;
+		};
+
 		clint_mtimer10: timer@70ac0a4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0a4000 0x00000000 0x00008000>;
@@ -2444,6 +2534,15 @@ clint_mtimer10: timer@70ac0a4000 {
 					      <&cpu43_intc 7>;
 		};
 
+		clint_stimer10: timer@70ac0ad000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0ad000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu40_intc 5>,
+					      <&cpu41_intc 5>,
+					      <&cpu42_intc 5>,
+					      <&cpu43_intc 5>;
+		};
+
 		clint_mtimer11: timer@70ac0b4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0b4000 0x00000000 0x00008000>;
@@ -2454,6 +2553,15 @@ clint_mtimer11: timer@70ac0b4000 {
 					      <&cpu47_intc 7>;
 		};
 
+		clint_stimer11: timer@70ac0bd000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0bd000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu44_intc 5>,
+					      <&cpu45_intc 5>,
+					      <&cpu46_intc 5>,
+					      <&cpu47_intc 5>;
+		};
+
 		clint_mtimer12: timer@70ac0c4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0c4000 0x00000000 0x00008000>;
@@ -2464,6 +2572,15 @@ clint_mtimer12: timer@70ac0c4000 {
 					      <&cpu51_intc 7>;
 		};
 
+		clint_stimer12: timer@70ac0cd000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0cd000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu48_intc 5>,
+					      <&cpu49_intc 5>,
+					      <&cpu50_intc 5>,
+					      <&cpu51_intc 5>;
+		};
+
 		clint_mtimer13: timer@70ac0d4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0d4000 0x00000000 0x00008000>;
@@ -2474,6 +2591,15 @@ clint_mtimer13: timer@70ac0d4000 {
 					      <&cpu55_intc 7>;
 		};
 
+		clint_stimer13: timer@70ac0dd000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0dd000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu52_intc 5>,
+					      <&cpu53_intc 5>,
+					      <&cpu54_intc 5>,
+					      <&cpu55_intc 5>;
+		};
+
 		clint_mtimer14: timer@70ac0e4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0e4000 0x00000000 0x00008000>;
@@ -2484,6 +2610,15 @@ clint_mtimer14: timer@70ac0e4000 {
 					      <&cpu59_intc 7>;
 		};
 
+		clint_stimer14: timer@70ac0ed000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0ed000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu56_intc 5>,
+					      <&cpu57_intc 5>,
+					      <&cpu58_intc 5>,
+					      <&cpu59_intc 5>;
+		};
+
 		clint_mtimer15: timer@70ac0f4000 {
 			compatible = "sophgo,sg2042-aclint-mtimer", "thead,c900-aclint-mtimer";
 			reg = <0x00000070 0xac0f4000 0x00000000 0x00008000>;
@@ -2493,5 +2628,14 @@ clint_mtimer15: timer@70ac0f4000 {
 					      <&cpu62_intc 7>,
 					      <&cpu63_intc 7>;
 		};
+
+		clint_stimer15: timer@70ac0fd000 {
+			compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+			reg = <0x00000070 0xac0fd000 0x00000000 0x00001000>;
+			interrupts-extended = <&cpu60_intc 5>,
+					      <&cpu61_intc 5>,
+					      <&cpu62_intc 5>,
+					      <&cpu63_intc 5>;
+		};
 	};
 };

-- 
2.47.3

