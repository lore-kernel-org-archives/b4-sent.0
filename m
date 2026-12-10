From: Richard Leitner <richard.leitner@linux.dev>
Date: Thu, 10 Dec 2026 17:15:55 +0100
Subject: [PATCH v2 1/3] dt-bindings: vendor-prefixes: add Vision Components
 GmbH
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-vc-mipi-ctrl-v2-1-3c9b6ee2c497@linux.dev>
References: <20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev>
In-Reply-To: <20261210-vc-mipi-ctrl-v2-0-3c9b6ee2c497@linux.dev>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>
Cc: Richard Leitner <richard.leitner@linux.dev>, 
 Alexander Stein <alexander.stein@ew.tq-group.com>, 
 Gyula Kelemen <gyula.kelemen@advasolutions.com>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-media@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796919380; l=992;
 i=richard.leitner@linux.dev; s=20250225; h=from:subject:message-id;
 bh=oSFOXZiD5iqsPhWaDFpjTkm8r+9hf7lQSVCeiLyhSns=;
 b=mIfwr6lyIZhBDbQlRfhlgNSKbnwbScKZ7uj7+rM54vayLOKFz3gp9eXm3YGg1qyAbwJRMkhio
 gx6qgU+DyR0A0xK52WrJQxPpCkrqyZt5mmbjQGWY4KUQxCAGIZdAA0+
X-Developer-Key: i=richard.leitner@linux.dev; a=ed25519;
 pk=8hZNyyyQFqZ5ruVJsSGBSPIrmJpfDm5HwHU4QVOP1Pk=
X-Endpoint-Received: by B4 Relay for richard.leitner@linux.dev/20250225 with auth_id=350
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add vendor prefix for Vision Components GmbH, a manufacturer of camera
modules. The prefix will be used in the Vision Components MIPI Camera
Controller driver.

Link: https://www.vision-components.com
Signed-off-by: Richard Leitner <richard.leitner@linux.dev>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 5471a06f93f10..f666bf8d34885 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1865,6 +1865,8 @@ patternProperties:
     description: Used for virtual device without specific vendor.
   "^vishay,.*":
     description: Vishay Intertechnology, Inc
+  "^vision-components,.*":
+    description: Vision Components GmbH
   "^visionox,.*":
     description: Visionox
   "^vitesse,.*":

-- 
2.53.0

