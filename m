From: Ricardo Pardini <ricardo@pardini.net>
Date: Sat, 05 Dec 2026 19:47:44 +0100
Subject: [PATCH v3 1/3] dt-bindings: vendor-prefixes: Add Mekotronics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-rk3588-mekotronics-r58x-pro-v3-1-1cef1cdf1e13@pardini.net>
References: <20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net>
In-Reply-To: <20261205-rk3588-mekotronics-r58x-pro-v3-0-1cef1cdf1e13@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Sebastian Reichel <sebastian.reichel@collabora.com>, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=893; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=tdZ5Gv+020lndTtofgOunypBXIjX4W1b3fbo3BuNVP4=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFFxXOE4SasI1vmOv4CqklbYsb534BTsaCjchc
 OXvrA9l7kGJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxRcVwAKCRA7Xj/jnsft
 6QZhCACxyLP/+3rIf7QeYpobLJlyYZhpzq7NHYcmljJPcqOfvqi0u1c9shPplAcqLsu+tA/AbKl
 m8oGLnf4NhOsoX4JZ8QTOosQVDTaFpzdoJgSNEU2FVC9aYFIWF8qXO/6j9nT0WvP8NU+/9AbWPL
 GfnOpll298S8GGfjuh4NxuIlPt4yXmCWQnYTBLvM7F8FQYPcergge4iOGg2QXXGu+UMXHinoZXi
 IM0BXA4btpND5CjA0ldUO1MOZHklg58k76/bR5aUsX5WNsfVB67doB+UqxIKdwRZiVPnHsxxh6g
 KnpBF6FEWiBPx3zLpwn4rj0eMslx2ACUC+nGtTeCTJ4q04/L
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mekotronics is a Chinese manufacturer of industrial mini PCs and
single board computers based on Rockchip SoCs.

Link: https://www.mekotronics.com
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

