From: Ricardo Pardini <ricardo@pardini.net>
Date: Sun, 06 Dec 2026 18:38:04 +0100
Subject: [PATCH 2/4] dt-bindings: arm: rockchip: Add Mixtile Blade 3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rk3588-mixtile-blade3-v1-2-49e5e73f3968@pardini.net>
References: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
In-Reply-To: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=893; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=TBRSUCjwozvfeaDYU13ZEARDv1Mpq2sPYYf9kvxgCBc=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFZ2LD881fSx3pk1E9jEf2qBz4HWzcREby41Cd
 scmTAb9tPSJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxWdiwAKCRA7Xj/jnsft
 6UavCACHXIwh4t7aSvuUysXUjnnhSbWNNmDpJ9CAOa1vaahaJVDIl8XGe+LHW3eVqDzaFOdcdwp
 qH4XVtQInKlglllWm6+hgPgBWZIPf1EdMAOUtixL+hA63YiPEjXg3S9UJdV+RbaO5OQ5eMjmQz5
 qFXutFYBRHEaYFa6IvTal3S7whFrUlTvCjP5hayVWBoh7bpBt4LvobXsRIqPW19cZb0P1AgyBMX
 Qv/6vauyG4SR+8410VXdKJKkk0Q6hevcx6FtdzB2i6ZWUMGeKeAAk/KB8HzmYkhgJUdWui0DFwE
 CKb7kY3IOsYL43TUOQ7Y4Yb/66vFr0GBNg7hoac/YFlyBiFQ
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
index a24949b163cf..bb418bf56eaf 100644
--- a/Documentation/devicetree/bindings/arm/rockchip.yaml
+++ b/Documentation/devicetree/bindings/arm/rockchip.yaml
@@ -864,6 +864,11 @@ properties:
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

