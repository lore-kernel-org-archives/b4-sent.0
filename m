From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 07 Dec 2026 00:44:20 +0800
Subject: [PATCH 1/4] dt-bindings: interrupt-controller:
 thead,c900-aclint-mswi: Add T-HEAD TH1520
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-th1520-aclint-v1-1-44c738580a61@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796575473; l=954;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=F0Y3UJZ1mMw9LBbdheICvpK+2iWnCbDyHH9QFnBNW5g=;
 b=l5SVHi1a/LcJSwB90YbADwIDGUt1IZfMHY+6CaVA4F4cZzGhI1I9gFdeRKxYNirVmBPe76cZz
 sFhB7pAXNfBBcncLd7p2eGdzF26huWmcJCeCnRoMb8XzSkloahKa62K
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The T-HEAD TH1520 CLINT uses the C900 ACLINT layout. Its MSWI is at
offset 0. Add a TH1520 compatible.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 .../devicetree/bindings/interrupt-controller/thead,c900-aclint-mswi.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-mswi.yaml b/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-mswi.yaml
index d17f5613612c..c4c9f26b69b5 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-mswi.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-mswi.yaml
@@ -17,6 +17,7 @@ properties:
           - enum:
               - sophgo,sg2042-aclint-mswi
               - sophgo,sg2044-aclint-mswi
+              - thead,th1520-aclint-mswi
           - const: thead,c900-aclint-mswi
       - items:
           - enum:

-- 
2.55.0

