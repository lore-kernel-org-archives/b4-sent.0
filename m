From: Ricardo Pardini <ricardo@pardini.net>
Date: Tue, 08 Dec 2026 16:47:51 +0100
Subject: [PATCH v2 2/4] dt-bindings: arm: rockchip: Add Mixtile Blade 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rk3588-mixtile-blade3-v2-2-be24817106e1@pardini.net>
References: <20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>
In-Reply-To: <20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=893; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=Hvv9lSABZCIFfgXoC0ToKY/5u3EBmLqCY2xIrvvhDgM=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCao9OW4SX+nyq9XMd/1L18Hd7YENl+YB73da
 kbz7gTx68CJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmqAAKCRA7Xj/jnsft
 6Xb9B/0VoqBfPYtBKgzjjwnmXunZ6IdQKX5q41L7glZufGiuQCmd3wL6G1DzDE7T6sTqWXAgfVA
 WrMwtksclZ9h5b/y5JDYXY4fltUZONs2MXby9A0PyQmgdu9zPEXT4dQfkhcnpXOROPRjQ1z/675
 G0zQPSPJpRF42nMkPlVUiqJdDs+FyKX3wLRkZqN55CwK7XSFeyw7xlEtNnTH4liV5jeiC1uDzJ0
 ieboipXcU5PzH7QT4lL6fTb1qho7yNr0nFi4mPCB7Ze7efdxl2gGoNmssmr/acM+SgaGJcHOru8
 HiwOm8192lLi7Jjgz9TIjqdmg9soEvnksGVdxerLBv5T8eNc
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible for the Mixtile Blade 3, a single board computer
based on the Rockchip RK3588 SoC.

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/arm/rockchip.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/rockchip.yaml b/Documentation/devicetree/bindings/arm/rockchip.yaml
index 887b0ca640af..33e0ce08f1b9 100644
--- a/Documentation/devicetree/bindings/arm/rockchip.yaml
+++ b/Documentation/devicetree/bindings/arm/rockchip.yaml
@@ -893,6 +893,11 @@ properties:
           - const: widora,mangopi-m28k
           - const: rockchip,rk3528
 
+      - description: Mixtile Blade 3
+        items:
+          - const: mixtile,blade3
+          - const: rockchip,rk3588
+
       - description: mqmaker MiQi
         items:
           - const: mqmaker,miqi

-- 
2.47.3

