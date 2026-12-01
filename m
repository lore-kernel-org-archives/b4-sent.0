From: Ricardo Pardini <ricardo@pardini.net>
Date: Tue, 01 Dec 2026 14:18:54 +0100
Subject: [PATCH 1/2] dt-bindings: arm: rockchip: Add Seeed Studio
 reComputer RK3576 Dev Kit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-rk3576-recomputer-devkit-v1-1-afd8fb9d7d4d@pardini.net>
References: <20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net>
In-Reply-To: <20261201-rk3576-recomputer-devkit-v1-0-afd8fb9d7d4d@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Zhangqun Ming <north_sea@qq.com>, Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1003; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=cFgv5d2r8WC1J0/sB1273VvTgO3lOmzQAs1/bhhbRdw=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrDslnUWTEJptL+bm4cMCDSzAhW+HbxSFuHnXVy
 CD3FlsWO6qJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaw7JZwAKCRA7Xj/jnsft
 6T+4CACGTZnDsqoYwUqR+qHqq4la2xPZRLsE0wGqdq9wVQz+T1bLhS7TkLs5WkEA0mneK549s2k
 oIRiZWSKvJm5vNksT2IuF8qwiZRq8Cf8rHhTnnF6g8KJZ2f1LADX2jKehM6WNtWiS3wtnKyRko9
 gKgvRUoz2N0akeV0AkkVNYuPf7yHI1Z4P+BUjLsEOHS/3HBGnAJVgUiHuqdJo2BQMBmKGTGzCDN
 W/olxCbeDSbwDBBIgqQ+wB2eP/lII/SgKf0jVjDLtkjPgCU9E2A0cKrSalIKvrujojoz8BTIZps
 u/S1KrstX7VK/Ea731nGg4O1NA6KT4MDfGWyDUYisBO9YO08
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

