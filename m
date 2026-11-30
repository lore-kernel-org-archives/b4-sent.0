From: Demeter Barna <me@fromdisposition.org>
Date: Mon, 30 Nov 2026 05:59:42 +0000
Subject: [PATCH 1/4] dt-bindings: vendor-prefixes: Add Razer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-razer-edge-v1-1-7cc9274057ab@fromdisposition.org>
References: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
In-Reply-To: <20261130-razer-edge-v1-0-7cc9274057ab@fromdisposition.org>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: devicetree@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Demeter Barna <me@fromdisposition.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796018424; l=811;
 i=me@fromdisposition.org; s=20261012; h=from:subject:message-id;
 bh=lG/mel5yQVFoK8DE0y28/tGK1uqIE/adjABFJlCpgbI=;
 b=9Po/+63rU1vfo2359Ph5VfX8eO2WDAh92mbYsUk/+8XIqDtFqDzJrmym9wZHiFigvGuLQCIfa
 yPygs54MPoCB+IT4se0pdPhOGDANVJ1WKkns0EFX+WzNhU8mZFN+VVJ
X-Developer-Key: i=me@fromdisposition.org; a=ed25519;
 pk=S0QFlGq1BQEaAtPPdAH8YKEOXMeRuSkTgctXuvtU+1Y=
X-Endpoint-Received: by B4 Relay for me@fromdisposition.org/20261012 with auth_id=1163
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Razer Inc. makes gaming hardware, including the Razer Edge handheld.

Signed-off-by: Demeter Barna <me@fromdisposition.org>
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index d307d3f62..4e11de551 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -1435,6 +1435,8 @@ patternProperties:
     description: Raydium Semiconductor Corp.
   "^raystar,.*":
     description: Raystar Optronics, Inc.
+  "^razer,.*":
+    description: Razer Inc.
   "^rda,.*":
     description: Unisoc Communications, Inc.
   "^realtek,.*":

-- 
2.53.0

