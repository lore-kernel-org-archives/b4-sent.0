From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 07 Dec 2026 00:44:21 +0800
Subject: [PATCH 2/4] dt-bindings: interrupt-controller:
 thead,c900-aclint-sswi: Add T-HEAD TH1520
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-th1520-aclint-v1-2-44c738580a61@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796575473; l=1017;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=LQjl2mj6bZk+By1NF8i9Q0ZHWzTLDWO72jrLWpM9c7A=;
 b=OkT+0OuLc3kU6sJsts7fHmnCBJscLNxRU533aiTu0TuwBublTjlbS6cIXgtiqYnwCpSiVU0t3
 ZFBmvTTrfcCCG/177oiLSCJSTRe4z6E7ZsHZj1e883KiRXVezFH/pzm
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The T-HEAD TH1520 CLINT uses the C900 ACLINT layout. Its SSWI is at
offset 0xc000. The SSWI raises supervisor software interrupts when
firmware sets MXSTATUS.CLINTEE. Add a TH1520 compatible.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 .../devicetree/bindings/interrupt-controller/thead,c900-aclint-sswi.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-sswi.yaml b/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-sswi.yaml
index 0b34ed5b4639..fab444437d6a 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-sswi.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/thead,c900-aclint-sswi.yaml
@@ -30,6 +30,7 @@ properties:
       - items:
           - enum:
               - sophgo,sg2044-aclint-sswi
+              - thead,th1520-aclint-sswi
           - const: thead,c900-aclint-sswi
       - items:
           - enum:

-- 
2.55.0

