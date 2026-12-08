From: Ricardo Pardini <ricardo@pardini.net>
Date: Tue, 08 Dec 2026 16:46:16 +0100
Subject: [PATCH v4 1/3] dt-bindings: vendor-prefixes: Add Mekotronics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rk3588-mekotronics-r58x-pro-v4-1-47ef3654f8be@pardini.net>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=963; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=BU/2I7a37Kfne+jc/o8TrLFkXgedxj9FJnYFYAeR890=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCZkX7X5jEIZho+UEjNx4s2o3AHXKhFCzJ/9X
 bsW/73a8jGJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmZAAKCRA7Xj/jnsft
 6eatB/9EpZJ4ByGTYcIFnIxyhKT+BN8t5IZ5sZ5FhO/qhLmIB8BYde/fLhQwmI/6ZDTH3UueGAS
 E+TIeWwdqxI7mvyyBVrZ2CyvIWa4uRvwJoGBhGlaSCUj0oJo/8OXV8jmmyXjqT+1LcEV4ijT/vY
 5oNjAeerLEYdFwL1an6MoCSOwhjN+aLtlF39vlB7fNOEJmNUeDmhRRZWPt7K12ku5Yl6GGG1DIn
 0T+LNhpo+FmqNvbPp/yxhB7x1651goqOHrY4rj27GpxaDqHNC3DeaYoIaF3v/jL8AKm2Kd6XLe7
 J/ARx1AR6HYUha2mMxNo1whjBLbuAOERvADElCpVYaIrUhM8
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mekotronics is a Chinese manufacturer of industrial mini PCs and
single board computers based on Rockchip SoCs.

Link: https://www.mekotronics.com
Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 5471a06f93f1..ddf06858856d 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1067,6 +1067,8 @@ patternProperties:
     description: Medion AG
   "^megachips,.*":
     description: MegaChips
+  "^mekotronics,.*":
+    description: Mekotronics Co., Ltd.
   "^mele,.*":
     description: Shenzhen MeLE Digital Technology Ltd.
   "^melexis,.*":

-- 
2.47.3

