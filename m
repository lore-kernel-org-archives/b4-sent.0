From: Liu Changjie <liuchangjie1228@gmail.com>
Date: Tue, 22 Dec 2026 23:54:28 +0800
Subject: [PATCH 2/3] dt-bindings: arm: rockchip: Add Tronlong
 TL3506-MiniEVM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-tl3506-minievm-v1-2-c48bdb63d136@gmail.com>
References: <20261222-b4-tl3506-minievm-v1-0-c48bdb63d136@gmail.com>
In-Reply-To: <20261222-b4-tl3506-minievm-v1-0-c48bdb63d136@gmail.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jonas Karlman <jonas@kwiboo.se>, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797954870; l=1114;
 i=liuchangjie1228@gmail.com; s=20261130; h=from:subject:message-id;
 bh=V38WwMLaxBtO2J4uehhoTr3ERRcN+LUYu4qP+ilTl68=;
 b=fXg1ENkbic21+GU6JUr0q4AMCY+X+2wRPaJ9d49dZcUXow9y4NHkQXD92MnYNhFpMLlhqyGjG
 8ksZI2d5ZI1Dhc6qf51zmzKEemgR3HElewjml90i7fJeit1yl3IONlM
X-Developer-Key: i=liuchangjie1228@gmail.com; a=ed25519;
 pk=i6BFrdiJNG0UOwuAiyXtF9ecxYEuqwWBjlQd1+CLrx4=
X-Endpoint-Received: by B4 Relay for liuchangjie1228@gmail.com/20261130 with auth_id=1931
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the compatible for the Tronlong TL3506-MiniEVM with SPI NAND.

The SPI NAND module routes SDMMC to the microSD slot on the carrier.
The eMMC variant lacks this interface and would need a separate
compatible.

Link: https://www.tronlong.com/productinfo173.html
Signed-off-by: Liu Changjie <liuchangjie1228@gmail.com>
---
 Documentation/devicetree/bindings/arm/rockchip.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/rockchip.yaml b/Documentation/devicetree/bindings/arm/rockchip.yaml
index a9f196c26..6c3ebb377 100644
--- a/Documentation/devicetree/bindings/arm/rockchip.yaml
+++ b/Documentation/devicetree/bindings/arm/rockchip.yaml
@@ -1411,6 +1411,11 @@ properties:
           - const: tsd,rk3588-tiger
           - const: rockchip,rk3588
 
+      - description: Tronlong TL3506-MiniEVM with SPI NAND
+        items:
+          - const: tronlong,tl3506-minievm
+          - const: rockchip,rk3506
+
       - description: Tronsmart Orion R68 Meta
         items:
           - const: tronsmart,orion-r68-meta

-- 
2.98.0

