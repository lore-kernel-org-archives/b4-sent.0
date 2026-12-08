From: Ricardo Pardini <ricardo@pardini.net>
Date: Tue, 08 Dec 2026 16:47:50 +0100
Subject: [PATCH v2 1/4] dt-bindings: vendor-prefixes: Add Mixtile
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rk3588-mixtile-blade3-v2-1-be24817106e1@pardini.net>
References: <20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>
In-Reply-To: <20261208-rk3588-mixtile-blade3-v2-0-be24817106e1@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=842; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=oKQwZpl7qKDJobfJvHYUV36QV3JZxVMsSAcKK2tTyfw=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrGCaoDy/kPI/rlrMsBy2jWRea2sgFTGko4YdXl
 T6cUDN0cIyJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxgmqAAKCRA7Xj/jnsft
 6VZICAChzV+32+Rpfbj/VFgUYWu/1EoiVL/ntT1vo73OCVj60Vcc1GqBWQ7aSrqRNEYqu7cowxH
 WGTvmvJuVPlxu7ei94AFA1gkmIvX444KJxs6upfdZM0WYUOhQpP0vb3sV6oNatl456qpq67Pvpu
 GY9cN4BHbN0lMYobSk4Ny0b7AyAJaMkHi5cvdU22UI5YQmHuLUWz3wfphk3X36ia294j3ihJs7P
 9K/WWXX+163HR2NmXa7B1OnJK6hgQWhGB8dvvFfv+xha4HOAG+uMBllITdnthqria0wrLFgw9AL
 7tljHp93SkiflWzsWuznFq+9TAA93BJ/FP1AqcyJPBunt/4+
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mixtile is a manufacturer of single board computers and edge devices
based on Rockchip SoCs.

Link: https://www.mixtile.com
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 0c7a61cccfd0..1b9b0984da64 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1144,6 +1144,8 @@ patternProperties:
     description: Mitsumi Electric Co., Ltd.
   "^mixel,.*":
     description: Mixel, Inc.
+  "^mixtile,.*":
+    description: Mixtile Limited
   "^miyoo,.*":
     description: Miyoo
   "^mntre,.*":

-- 
2.47.3

