From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 07 Dec 2026 00:44:23 +0800
Subject: [PATCH 4/4] riscv: dts: thead: th1520: describe the CLINT as
 ACLINT devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-th1520-aclint-v1-4-44c738580a61@iscas.ac.cn>
References: <20261207-th1520-aclint-v1-0-44c738580a61@iscas.ac.cn>
In-Reply-To: <20261207-th1520-aclint-v1-0-44c738580a61@iscas.ac.cn>
To: Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Inochi Amaoto <inochiama@outlook.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Drew Fustini <fustini@kernel.org>, Guo Ren <guoren@kernel.org>, 
 Fu Wei <wefu@redhat.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: Han Gao <rabenda.cn@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-riscv@lists.infradead.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796575473; l=2001;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=RypsdHbBDD9rLsMC9iUHanfRhguKiVYYYSfjdptG+zs=;
 b=h6IsKCnPM8mbzxe4s3YRAfShKqD+ymHHxr9Gqpbwf/3JgqWxaf0OOkeVWA1xkmbjCHjCcrq4e
 KU/jS04HW/wCiWfdS6G5UJ6wXSK1nbOowHeBXrajMeg5w+cCY9dbcHx
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TH1520 CLINT uses the C900 ACLINT layout. Describe it as MSWI,
MTIMER and SSWI nodes. Linux then sends IPIs through the SSWI instead
of the SBI.

The SSWI needs firmware to set MXSTATUS.CLINTEE.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 arch/riscv/boot/dts/thead/th1520.dtsi | 29 ++++++++++++++++++++++-------
 1 file changed, 22 insertions(+), 7 deletions(-)

diff --git a/arch/riscv/boot/dts/thead/th1520.dtsi b/arch/riscv/boot/dts/thead/th1520.dtsi
index b01a94785d87..7ef083909442 100644
--- a/arch/riscv/boot/dts/thead/th1520.dtsi
+++ b/arch/riscv/boot/dts/thead/th1520.dtsi
@@ -280,13 +280,28 @@ plic: interrupt-controller@ffd8000000 {
 			riscv,ndev = <240>;
 		};
 
-		clint: timer@ffdc000000 {
-			compatible = "thead,th1520-clint", "thead,c900-clint";
-			reg = <0xff 0xdc000000 0x0 0x00010000>;
-			interrupts-extended = <&cpu0_intc 3>, <&cpu0_intc 7>,
-					      <&cpu1_intc 3>, <&cpu1_intc 7>,
-					      <&cpu2_intc 3>, <&cpu2_intc 7>,
-					      <&cpu3_intc 3>, <&cpu3_intc 7>;
+		aclint_mswi: interrupt-controller@ffdc000000 {
+			compatible = "thead,th1520-aclint-mswi", "thead,c900-aclint-mswi";
+			reg = <0xff 0xdc000000 0x0 0x4000>;
+			interrupts-extended = <&cpu0_intc 3>, <&cpu1_intc 3>,
+					      <&cpu2_intc 3>, <&cpu3_intc 3>;
+		};
+
+		aclint_mtimer: timer@ffdc004000 {
+			compatible = "thead,th1520-aclint-mtimer", "thead,c900-aclint-mtimer";
+			reg = <0xff 0xdc004000 0x0 0x8000>;
+			reg-names = "mtimecmp";
+			interrupts-extended = <&cpu0_intc 7>, <&cpu1_intc 7>,
+					      <&cpu2_intc 7>, <&cpu3_intc 7>;
+		};
+
+		aclint_sswi: interrupt-controller@ffdc00c000 {
+			compatible = "thead,th1520-aclint-sswi", "thead,c900-aclint-sswi";
+			reg = <0xff 0xdc00c000 0x0 0x1000>;
+			#interrupt-cells = <0>;
+			interrupt-controller;
+			interrupts-extended = <&cpu0_intc 1>, <&cpu1_intc 1>,
+					      <&cpu2_intc 1>, <&cpu3_intc 1>;
 		};
 
 		rst_vi: reset-controller@ffe4040100 {

-- 
2.55.0

