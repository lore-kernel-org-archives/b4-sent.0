From: Ricardo Pardini <ricardo@pardini.net>
Date: Tue, 08 Dec 2026 16:46:17 +0100
Subject: [PATCH v4 2/3] dt-bindings: arm: rockchip: Add Mekotronics
 R58X-Pro
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rk3588-mekotronics-r58x-pro-v4-2-47ef3654f8be@pardini.net>
References: <20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be@pardini.net>
In-Reply-To: <20261208-rk3588-mekotronics-r58x-pro-v4-0-47ef3654f8be@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=977; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=27EU4ho1M8OpFIJD+vnrnUcssGqmQA6cyWAPdWaLPac=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCZlq07+E0qAbr2arXWWe65SbQUdn4wavMVY2
 h55LEV8hHKJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmZQAKCRA7Xj/jnsft
 6afKB/4kIv39TCo6lw+6LxM8vk/m/GyH1uruMcyhLly7u6+lPqhxqhH77K41uU1wNdmp0b0/n0p
 iXTA3hMvL/ovjvlU+Dd//iDFPny4qEbKYxKvd9hmS+GuwTprrwOn6MR/JiP0JIKPTY9+cmGSgaj
 enE9+QnG2A1jweOUubf9XGDQlheWWyrIZsQL7i3JUN0vlyo1nc1mHw2wIeMYN76hRc4UjSA6M7t
 JhHVVbUudP/60hZAC86ovbvCW7e4J+8yinCQQEBgRQKeoP8RJiSvMF6P7ReJruRCQOmnRDDjVla
 k+xVVh7g0U/BZuCmIqkmHkuD4DzWmPYmZEFyhIWnw5TihhZX
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible for the Mekotronics R58X-Pro, an industrial mini PC
based on the Rockchip RK3588 SoC.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/arm/rockchip.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/rockchip.yaml b/Documentation/devicetree/bindings/arm/rockchip.yaml
index a24949b163cf..e8817cebdba9 100644
--- a/Documentation/devicetree/bindings/arm/rockchip.yaml
+++ b/Documentation/devicetree/bindings/arm/rockchip.yaml
@@ -864,6 +864,11 @@ properties:
           - const: widora,mangopi-m28k
           - const: rockchip,rk3528
 
+      - description: Mekotronics R58X-Pro
+        items:
+          - const: mekotronics,r58x-pro
+          - const: rockchip,rk3588
+
       - description: mqmaker MiQi
         items:
           - const: mqmaker,miqi

-- 
2.47.3

