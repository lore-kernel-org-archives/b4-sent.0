From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:35 +0800
Subject: [PATCH 02/12] dt-bindings: timer: snps,dw-apb-timer: Add the
 Sophgo SG2042 timer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-2-f0466c2bda53@iscas.ac.cn>
References: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
In-Reply-To: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Chao Wei <chao.wei@sophgo.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Richard Cochran <richardcochran@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, devicetree@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-riscv@lists.infradead.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>, 
 netdev@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=1622;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=LpOeI5PYsQndUAYHYOtm0HfrBCWG6lfE4O6EAdLUAyg=;
 b=AnIrP66CL1xCYVWx/gNi9GGmcIisLHHEO11W26+zo0MXDPgXlQUi65772EcJWEtFm4+KNg6x9
 v6bIZosg9b8CB7XPWtHPtLyJqoabM3XBnWEx2r+lDUjMs4RL5XRgeDR
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a compatible for the SG2042 DesignWare APB timer that the harts of
both sockets of a dual-socket system read at the same address. It runs
as a free-running counter and needs both of its clocks.

The generic DW APB timer driver would claim a node with the
snps,dw-apb-timer fallback as a clock event device, so the compatible
has no fallback.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 .../devicetree/bindings/timer/snps,dw-apb-timer.yaml | 20 +++++++++++++++++++-
 1 file changed, 19 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/timer/snps,dw-apb-timer.yaml b/Documentation/devicetree/bindings/timer/snps,dw-apb-timer.yaml
index d33c9205a9093c1da564d4d508f9ea7261486c52..baea8d63f8e0925217cabfbff8786734b7d6a479 100644
--- a/Documentation/devicetree/bindings/timer/snps,dw-apb-timer.yaml
+++ b/Documentation/devicetree/bindings/timer/snps,dw-apb-timer.yaml
@@ -12,7 +12,9 @@ maintainers:
 properties:
   compatible:
     oneOf:
-      - const: snps,dw-apb-timer
+      - enum:
+          - snps,dw-apb-timer
+          - sophgo,sg2042-timer
       - enum:
           - snps,dw-apb-timer-sp
           - snps,dw-apb-timer-osc
@@ -48,6 +50,22 @@ required:
   - reg
   - interrupts
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: sophgo,sg2042-timer
+    then:
+      properties:
+        clocks:
+          minItems: 2
+        clock-names:
+          minItems: 2
+      required:
+        - clocks
+        - clock-names
+
 oneOf:
   - required:
       - clocks

-- 
2.47.3

