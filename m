From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 05 Dec 2026 19:47:45 +0100
Subject: [PATCH v3 2/3] dt-bindings: arm: rockchip: Add Mekotronics
 R58X-Pro
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-rk3588-mekotronics-r58x-pro-v3-2-1cef1cdf1e13@pardini.net>
References: <20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net>
In-Reply-To: <20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=907; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=2G78J0UgfXoTrXCAbZ5jv/J7JIo2b+DqfUU1E8WzZBA=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFFxX2GSN23ByAI3fbB0UWsIW4oawG8pqXDg2N
 zXhx3TZ90SJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxRcVwAKCRA7Xj/jnsft
 6SzeCACtT0bX9tJWVE/gv7ALO6R5zntW4dHORWEbLqZKgvlQniwVGQLGoLPi2ogJtupMGKMucXr
 MHF7eCdApFu9Ol3E7gV3Xe9ojsT2StIjnAaggsgD6gNNk12q7DK/bddzXzKLUXvlY8CfqohqF8y
 fI4yEyS4/Hifby6hZOhnL+uV+f+ZqU50xW+8FwxYcBLYOzVa5JNg4keop5RqsWiGICneMU4oqO+
 sVrbauZr1mUPNr8Oaerf3yjE2bkPl7FvLhEh1yNUxdX15HPXcelauxu+6aH2DptnPivBnTuXeEv
 f518/LTvC9Wqyd0bL0nRhQ4YJLA/8WcfjDGNXgFcPxvy5BgW
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible for the Mekotronics R58X-Pro, an industrial mini PC
based on the Rockchip RK3588 SoC.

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

