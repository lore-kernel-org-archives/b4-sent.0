From: Han Gao <gaohan@iscas.ac.cn>
Date: Mon, 07 Dec 2026 00:44:22 +0800
Subject: [PATCH 3/4] dt-bindings: timer: thead,c900-aclint-mtimer: Add
 T-HEAD TH1520
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-th1520-aclint-v1-3-44c738580a61@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796575473; l=924;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=udZypikmOCvwGpNdgKatUL4AP4Cd2AkXMBp9ya7XAZU=;
 b=h4rG0NDMcowHyjCxkrtExbagxv4K3MkH5VwJAeDiDmbNDc3NLEdbXAELul4nlEVO4kGfrGOD5
 upGvbHfDBKJCzgkBUOUVPF1CDZf8hWjTZnjkH9QUk7vn/r2dmqERUmW
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The T-HEAD TH1520 CLINT uses the C900 ACLINT layout. Its MTIMER
compares are at offset 0x4000. Add a TH1520 compatible.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 Documentation/devicetree/bindings/timer/thead,c900-aclint-mtimer.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/timer/thead,c900-aclint-mtimer.yaml b/Documentation/devicetree/bindings/timer/thead,c900-aclint-mtimer.yaml
index 082378b04d72..0502273c41ba 100644
--- a/Documentation/devicetree/bindings/timer/thead,c900-aclint-mtimer.yaml
+++ b/Documentation/devicetree/bindings/timer/thead,c900-aclint-mtimer.yaml
@@ -17,6 +17,7 @@ properties:
           - enum:
               - sophgo,sg2042-aclint-mtimer
               - sophgo,sg2044-aclint-mtimer
+              - thead,th1520-aclint-mtimer
           - const: thead,c900-aclint-mtimer
       - items:
           - enum:

-- 
2.55.0

