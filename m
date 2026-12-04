From: Ricardo Pardini <ricardo@pardini.net>
Date: Fri, 04 Dec 2026 12:49:09 +0100
Subject: [PATCH v2 1/2] dt-bindings: arm: rockchip: Add Seeed Studio
 reComputer RK3576 Dev Kit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-rk3576-recomputer-devkit-v2-1-d44d449c100e@pardini.net>
References: <20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net>
In-Reply-To: <20261204-rk3576-recomputer-devkit-v2-0-d44d449c100e@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Zhangqun Ming <north_sea@qq.com>, Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1003; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=cFgv5d2r8WC1J0/sB1273VvTgO3lOmzQAs1/bhhbRdw=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrEqi1WLUpLqy3pGc6m4ilP4EuxAX9J/lvLAgBL
 fmuY8/KH2CJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxKotQAKCRA7Xj/jnsft
 6Rv3B/9E3GgJKjIK8WFHZHlozXHM2ub4QnIBhG8K7KyIp0sCS+XZTi8Nqges7PN6gSO0wcmuPpv
 9EreAnMG4WOw3hMMPtIRgYoCEeIaaSwkzc8NdYQAPlU7Eco1lp4OFzbnsC4KwLN7YmnWf6Jzdsz
 Ob+Cn4x1bEEZ+nEMK1WMnISeiNnunQI31rhzgd7G20oZrCkQTm2zErdn+wXRwEaONu2zDu8KGPC
 jl4Szf7hE2aYILlWQeo0KqLa5MBWSwpqDkJBieCGjh6kxmaUevxGOtO8EZU0BD0DrpNdrwHgPoI
 yHdrinZIi8SJKGlM30Kpn9WL9VjxcKyabWMirRlkQorfweAl
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the board compatible for the Seeed Studio reComputer RK3576 Dev Kit,
a development kit based on the Rockchip RK3576 SoC.

Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/arm/rockchip.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/rockchip.yaml b/Documentation/devicetree/bindings/arm/rockchip.yaml
index 887b0ca640af..124819b94263 100644
--- a/Documentation/devicetree/bindings/arm/rockchip.yaml
+++ b/Documentation/devicetree/bindings/arm/rockchip.yaml
@@ -1332,6 +1332,11 @@ properties:
           - const: sakurapi,rk3308-sakurapi-rk3308b
           - const: rockchip,rk3308
 
+      - description: Seeed Studio reComputer RK3576 Dev Kit
+        items:
+          - const: seeed,recomputer-rk3576-devkit
+          - const: rockchip,rk3576
+
       - description: Sinovoip RK3308 Banana Pi P2 Pro
         items:
           - const: sinovoip,rk3308-bpi-p2pro

-- 
2.47.3

