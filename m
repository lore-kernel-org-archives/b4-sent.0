From: Richard Leitner <richard.leitner@linux.dev>
Date: Thu, 17 Dec 2026 13:20:52 +0100
Subject: [PATCH v3 1/3] dt-bindings: vendor-prefixes: add Vision Components
 GmbH
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-vc-mipi-ctrl-v3-1-f3ae3b8cf5ff@linux.dev>
References: <20261217-vc-mipi-ctrl-v3-0-f3ae3b8cf5ff@linux.dev>
In-Reply-To: <20261217-vc-mipi-ctrl-v3-0-f3ae3b8cf5ff@linux.dev>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797510062; l=1053;
 i=richard.leitner@linux.dev; s=20250225; h=from:subject:message-id;
 bh=kIyjk1VPxgVwiAAmNRC5TdhGp2L8q9aQNDdkU0Taho8=;
 b=NbHOo1y17hxponMUTPPAAiUp1TKxRXwYaGqKkHxrQINC/5HkbCWRc7v/7qHSqVieX8gbJU4XP
 Bx3Pr6RNSXGAcUUPP1IS+aZirbdTi4mBME4Xbbu0ta/GV5X5FQKrcqp
X-Developer-Key: i=richard.leitner@linux.dev; a=ed25519;
 pk=8hZNyyyQFqZ5ruVJsSGBSPIrmJpfDm5HwHU4QVOP1Pk=
X-Endpoint-Received: by B4 Relay for richard.leitner@linux.dev/20250225 with auth_id=350
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add vendor prefix for Vision Components GmbH, a manufacturer of camera
modules. The prefix will be used in the Vision Components MIPI Camera
Controller driver.

Link: https://www.vision-components.com
Acked-by: Alexander Stein <alexander.stein@ew.tq-group.com>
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

