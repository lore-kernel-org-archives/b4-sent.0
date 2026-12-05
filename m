From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 05 Dec 2026 18:44:40 +0100
Subject: [PATCH v3 1/2] dt-bindings: arm: rockchip: Add Seeed Studio
 reComputer RK3576 Dev Kit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-rk3576-recomputer-devkit-v3-1-eafd1788c36c@pardini.net>
References: <20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net>
In-Reply-To: <20261205-rk3576-recomputer-devkit-v3-0-eafd1788c36c@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Zhangqun Ming <north_sea@qq.com>, Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1003; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=cFgv5d2r8WC1J0/sB1273VvTgO3lOmzQAs1/bhhbRdw=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFE2T38zavheK7OKip1tqCP8VRhegFBRcyUGbn
 +enRFDC/ACJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxRNkwAKCRA7Xj/jnsft
 6QY/B/0fwUlF5J3Ja+PLbo2r/CkQvn15hmy3Xdje1qejdgM4wYBtNdfPBDPQcPYE0EJHoNR/Rxl
 tiLyCr7Eutz58kN6dFdn2VnalKSFr4FVlNTFd3ybfG7FWK794Vu7RDHm/KNnmzUTvk3/1wV5I6G
 Apmn/5Cy80oL/pBlOnbyEnd0pjPPfpDzUQmuU+OqzfWHB2SXUCez3h6kNa0S/jXIM3YYZowLoPw
 Qfp4WjBP/OafL6RNR1aojmTM1tJ5vD2CUpAXuojrGVs/VyUg0F9xOb9do9CuQEBTO7Gykv/5kxc
 kFkMSrFeH22BpXMQVtE367HVH+i7vEt8mMcOHWJvqfwqovFA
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

