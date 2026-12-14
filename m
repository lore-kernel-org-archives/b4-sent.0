From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 14 Dec 2026 17:58:59 +0800
Subject: [PATCH 2/6] dt-bindings: timer: Add T-HEAD C900 ACLINT supervisor
 timer compare registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-sg2042-stimer-v1-2-1b6fd4be939c@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797242344; l=2442;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=h92qdaCfFwfvUUMY0uUNxlv0DJhY2h9kY0xwBMSkjQE=;
 b=4RD58/ljyu8F/npJ3bffTvm8zofAUu8DR9tyBdAMSAwayEfq8784sabcjSKGe92GpRMHLPsdA
 TRx1ztN7vpPBBC7/iBhyBslIc1kw/3KCJxp9Vc4COV8oWhKL/FWHiZD
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a binding for the per-hart supervisor timer compare registers of
the T-HEAD C900 CLINT.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 .../bindings/timer/thead,c900-aclint-stimer.yaml   | 58 ++++++++++++++++++++++
 1 file changed, 58 insertions(+)

diff --git a/Documentation/devicetree/bindings/timer/thead,c900-aclint-stimer.yaml b/Documentation/devicetree/bindings/timer/thead,c900-aclint-stimer.yaml
new file mode 100644
index 0000000000000000000000000000000000000000..42937897f15f2728082eb1af81de63aa812d2d5e
--- /dev/null
+++ b/Documentation/devicetree/bindings/timer/thead,c900-aclint-stimer.yaml
@@ -0,0 +1,58 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/timer/thead,c900-aclint-stimer.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: T-HEAD C900 ACLINT Supervisor Timer Compare Registers
+
+maintainers:
+  - Han Gao <gaohan@iscas.ac.cn>
+
+description:
+  The T-HEAD C900 CLINT has a 64-bit supervisor timer compare register for
+  each hart. When the MTIME value reaches the value of a compare register,
+  the register raises the supervisor timer interrupt of its hart. The
+  ACLINT specification does not define these registers.
+
+  The registers raise interrupts only when firmware enables them, and
+  supervisor software can access them only when firmware allows it. A node
+  describes registers that firmware has made usable in this way.
+
+properties:
+  compatible:
+    items:
+      - enum:
+          - sophgo,sg2042-aclint-stimer
+      - const: thead,c900-aclint-stimer
+
+  reg:
+    items:
+      - description: Supervisor timer compare registers, one 64-bit
+          register for each hart
+
+  interrupts-extended:
+    description:
+      Entry N is the supervisor timer interrupt of the hart whose compare
+      register is at offset N * 8.
+    minItems: 1
+    maxItems: 4095
+
+additionalProperties: false
+
+required:
+  - compatible
+  - reg
+  - interrupts-extended
+
+examples:
+  - |
+    timer@ac00d000 {
+      compatible = "sophgo,sg2042-aclint-stimer", "thead,c900-aclint-stimer";
+      reg = <0xac00d000 0x00001000>;
+      interrupts-extended = <&cpu1intc 5>,
+                            <&cpu2intc 5>,
+                            <&cpu3intc 5>,
+                            <&cpu4intc 5>;
+    };
+...

-- 
2.47.3

