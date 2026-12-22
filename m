From: Liu Changjie <liuchangjie1228@gmail.com>
Date: Tue, 22 Dec 2026 23:54:27 +0800
Subject: [PATCH 1/3] dt-bindings: vendor-prefixes: Add Tronlong
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-tl3506-minievm-v1-1-c48bdb63d136@gmail.com>
References: <20261222-b4-tl3506-minievm-v1-0-c48bdb63d136@gmail.com>
In-Reply-To: <20261222-b4-tl3506-minievm-v1-0-c48bdb63d136@gmail.com>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Jonas Karlman <jonas@kwiboo.se>, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797954870; l=895;
 i=liuchangjie1228@gmail.com; s=20261130; h=from:subject:message-id;
 bh=IQOhMkEQKIGLkhzGKPRX3sluJjcNeprgrZsJSNTG7iE=;
 b=a+OrAIwgwVbLEszcB5of0IuDmCeVjvq02wBta7xNrmqoKxX0MpXs1XfH0YaXc60Yo1d0oqGP6
 s/rJjW24LV6AB7fFqkwZlRuU5k8omy6Ys0bCrtbH7IzOE6D19aKpWue
X-Developer-Key: i=liuchangjie1228@gmail.com; a=ed25519;
 pk=i6BFrdiJNG0UOwuAiyXtF9ecxYEuqwWBjlQd1+CLrx4=
X-Endpoint-Received: by B4 Relay for liuchangjie1228@gmail.com/20261130 with auth_id=1931
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a prefix for Guangzhou Tronlong Electronic Technology Co., Ltd.,
a manufacturer of embedded modules and evaluation boards.

Signed-off-by: Liu Changjie <liuchangjie1228@gmail.com>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 3dbc42c2a..b939d50da 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1813,6 +1813,8 @@ patternProperties:
     description: Traverse Technologies Australia Pty Ltd
   "^tronfy,.*":
     description: Tronfy
+  "^tronlong,.*":
+    description: Guangzhou Tronlong Electronic Technology Co., Ltd.
   "^tronsmart,.*":
     description: Tronsmart
   "^truly,.*":

-- 
2.98.0

